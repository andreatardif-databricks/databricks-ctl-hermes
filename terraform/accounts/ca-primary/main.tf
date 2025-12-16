# ==============================================================================
# KHP WEBCHAT EXPORT INFRASTRUCTURE - ca-primary Account
# ==============================================================================
# This configuration creates:
# 1. ECR repository for Lambda container images
# 2. Lambda function for exporting KHP webchat data
# 3. IAM roles and policies for Secrets Manager, RDS access, and cross-account S3
# 4. VPC security groups for RDS connectivity
#
# Design Rationale:
# - Reuses existing hermes ECR module pattern (terraform/modules/ecr)
# - Lambda runs in VPC for RDS access (no public internet needed)
# - Secrets Manager for encryption keys and DB credentials
# - Cross-account S3 write for secure delivery to KHP
# - Manual invocation only (no triggers, no public endpoints)
# ==============================================================================

# ==============================================================================
# ECR REPOSITORY
# ==============================================================================
# ECR repository for storing Lambda container images
# Built and pushed via GitHub Actions workflow (.github/workflows/khp-webchat-export.yml)

module "khp_export_ecr" {
  source = "../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  repository_name = "khp-webchat-export"

  # Enable image scanning for security
  scan_on_push = true

  # Mutable tags to allow latest tag updates during development
  image_tag_mutability = "MUTABLE"

  # Use AES256 encryption (default)
  encryption_type = "AES256"

  common_tags = var.common_tags
}

# ==============================================================================
# LAMBDA SECURITY GROUP
# ==============================================================================
# Security group for Lambda function to access RDS
# Egress rules allow:
# - MySQL traffic to RDS (port 3306)
# - HTTPS for Secrets Manager and S3 (via VPC endpoints or internet)
#
# Note: No generic security group module exists, so we create it inline
# following the pattern used in other hermes modules

resource "aws_security_group" "lambda" {
  name_prefix = "${var.project_name}-${var.environment}-khp-webchat-export-"
  description = "Security group for KHP export Lambda function"
  vpc_id      = var.vpc_id

  # Egress to RDS on MySQL port
  egress {
    description     = "MySQL access to Platform RDS"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [var.rds_security_group_id]
  }

  # Egress for AWS service API calls (HTTPS)
  # Required for Secrets Manager and S3 access
  egress {
    description = "HTTPS for AWS service API calls (Secrets Manager, S3)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-khp-webchat-export"
    Purpose = "lambda-rds-access"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# ==============================================================================
# LAMBDA FUNCTION
# ==============================================================================
# Lambda function for KHP webchat export using the generic compute/lambda module
# The module handles IAM role, CloudWatch logs, and Lambda function creation
# We inject custom IAM policies for Secrets Manager and S3 access

module "khp_webchat_export_lambda" {
  source = "../../modules/compute/lambda"

  # Required variables
  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  common_tags  = var.common_tags

  # Lambda-specific configuration
  function_name  = "khp-webchat-export"
  lambda_purpose = "khp-data-export"

  # Container image from ECR
  ecr_image_uri = "${module.khp_export_ecr.repository_url}:latest"

  # Lambda configuration
  lambda_timeout     = var.lambda_timeout
  lambda_memory_size = var.lambda_memory_size
  log_retention_days = var.log_retention_days
  log_level          = "INFO"

  # VPC configuration for RDS access
  vpc_config = {
    subnet_ids         = var.subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  # Environment variables for Lambda function
  lambda_environment_variables = {
    ENCRYPTION_SECRET_ARN = var.encryption_key_secret_arn
    DB_SECRET_ARN         = var.db_credentials_secret_arn
    DESTINATION_BUCKET    = var.khp_s3_bucket_name
    DESTINATION_PREFIX    = var.khp_s3_prefix
  }

  # Additional IAM policy statements for Secrets Manager and S3 access
  # These are specific to KHP export and not part of the base Lambda module
  additional_iam_policy_statements = [
    # Secrets Manager read access for encryption key and DB credentials
    {
      Sid    = "SecretsManagerReadAccess"
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue",
        "secretsmanager:DescribeSecret"
      ]
      Resource = [
        var.encryption_key_secret_arn,
        var.db_credentials_secret_arn
      ]
    },
    # Cross-account S3 write access for CSV delivery to KHP
    {
      Sid    = "S3CrossAccountWrite"
      Effect = "Allow"
      Action = [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ]
      Resource = "arn:aws:s3:::${var.khp_s3_bucket_name}/${var.khp_s3_prefix}*"
      Condition = {
        StringEquals = {
          "s3:x-amz-server-side-encryption" = "AES256"
        }
      }
    }
  ]

  # No cross-account role needed (setting to null uses default)
  cross_account_role_arn = null
  external_id            = null
}
