# ==============================================================================
# MHI DATA EXPORT INFRASTRUCTURE - uk-primary Account
# ==============================================================================
# This configuration creates:
# 1. ECR repository for Lambda container images
# 2. Lambda function for exporting MHI data (Python with Parquet support)
# 3. IAM roles and policies for Secrets Manager, RDS access, and cross-account S3
# 4. VPC security groups for RDS connectivity
#
# Design Rationale:
# - Python Lambda with PyArrow for native Parquet support (MHI's preferred format)
# - Reuses existing hermes ECR module pattern (terraform/modules/ecr)
# - Lambda runs in VPC for Aurora MySQL access (no public internet needed)
# - Secrets Manager for DB credentials
# - Cross-account S3 write for secure delivery to MHI
# - Manual invocation only (no triggers, no public endpoints)
#
# DATA-1732: MHI Data Export Infrastructure
# ==============================================================================

# ==============================================================================
# ECR REPOSITORY
# ==============================================================================
# ECR repository for storing Lambda container images
# Built and pushed via GitHub Actions workflow (.github/workflows/mhi-data-export.yml)

module "mhi_export_ecr" {
  source = "../../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  repository_name = "mhi-data-export"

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
# Security group for Lambda function to access Aurora MySQL
# Uses the generic networking/security_group module for reusability

module "mhi_export_lambda_sg" {
  source = "../../../modules/networking/security_group"

  project_name = var.project_name
  environment  = var.environment
  name         = "mhi-data-export"
  description  = "Security group for MHI export Lambda function"
  vpc_id       = var.vpc_id
  purpose      = "lambda-rds-access"

  # Ingress rules - allow HTTPS from self for VPC endpoint access
  ingress_rules = [
    {
      description = "HTTPS from Lambda to VPC endpoints (self-referencing)"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      self        = true
    }
  ]

  # Egress rules for Lambda function
  egress_rules = [
    {
      description     = "MySQL access to Aurora RDS"
      from_port       = 3306
      to_port         = 3306
      protocol        = "tcp"
      security_groups = [var.rds_security_group_id]
      cidr_blocks     = []
    },
    {
      description = "HTTPS to VPC endpoints (self-referencing)"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      self        = true
    },
    {
      description = "HTTPS to internet for cross-account S3 access (via NAT Gateway)"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  ]

  common_tags = var.common_tags
}

# ==============================================================================
# RDS SECURITY GROUP INGRESS RULE
# ==============================================================================
# Allow the MHI export Lambda to connect to the Aurora MySQL instance
# Uses the security group module in rules-only mode to add ingress to existing RDS SG

module "rds_lambda_ingress" {
  source = "../../../modules/networking/security_group"

  # Rules-only mode - add rules to existing security group without creating a new one
  existing_security_group_id = var.rds_security_group_id

  ingress_rules = [
    {
      description     = "MySQL from MHI data export Lambda"
      from_port       = 3306
      to_port         = 3306
      protocol        = "tcp"
      security_groups = [module.mhi_export_lambda_sg.security_group_id]
    }
  ]
}

# ==============================================================================
# VPC ENDPOINTS MODULE
# ==============================================================================
# Use the VPC module in existing VPC mode to create VPC endpoints:
# - Secrets Manager endpoint for Lambda to access secrets in private subnet
# - S3 Gateway endpoint for Lambda to upload Parquet to MHI S3

# Lookup route tables for Lambda's private subnets (required for S3 Gateway endpoint)
data "aws_route_table" "lambda_subnets" {
  for_each  = toset(var.subnet_ids)
  subnet_id = each.value
}

module "vpc_endpoints" {
  source = "../../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment
  common_tags  = var.common_tags

  # Existing VPC mode - only create endpoints, not VPC infrastructure
  use_existing_vpc            = true
  existing_vpc_id             = var.vpc_id
  existing_subnet_ids         = var.subnet_ids
  existing_security_group_ids = [module.mhi_export_lambda_sg.security_group_id]
  existing_route_table_ids    = [for rt in data.aws_route_table.lambda_subnets : rt.route_table_id]

  # Disable private DNS since existing VPC may lack DNS support/hostnames attributes
  enable_private_dns = false

  # Enable Secrets Manager and S3 endpoints
  enable_vpc_endpoints = true
  vpc_endpoints = {
    s3             = true  # Required for Lambda to upload Parquet to MHI S3 bucket
    ec2            = false
    ssm            = false
    ssmmessages    = false
    ec2messages    = false
    sts            = true  # Required for Lambda to assume cross-account role
    secretsmanager = true  # Required for Lambda to access DB credentials
  }
}

# ==============================================================================
# LAMBDA FUNCTION
# ==============================================================================
# Lambda function for MHI data export using the generic compute/lambda module
# Python runtime with PyArrow for Parquet export support
# The module handles IAM role, CloudWatch logs, and Lambda function creation
# We inject custom IAM policies for Secrets Manager and S3 access

module "mhi_data_export_lambda" {
  source = "../../../modules/compute/lambda"

  # Required variables
  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  common_tags  = var.common_tags

  # Lambda-specific configuration
  function_name  = "mhi-data-export"
  lambda_purpose = "mhi-data-export"

  # Container image from ECR
  ecr_image_uri = "${module.mhi_export_ecr.repository_url}:latest"

  # Lambda configuration
  lambda_timeout     = var.lambda_timeout
  lambda_memory_size = var.lambda_memory_size
  log_retention_days = var.log_retention_days
  log_level          = "INFO"

  # VPC configuration for RDS access
  vpc_config = {
    subnet_ids         = var.subnet_ids
    security_group_ids = [module.mhi_export_lambda_sg.security_group_id]
  }

  # Environment variables for Lambda function
  lambda_environment_variables = {
    DB_SECRET_ARN            = var.db_credentials_secret_arn
    S3_BUCKET_NAME           = var.mhi_s3_bucket_name
    DESTINATION_PREFIX       = var.mhi_s3_prefix
    CROSS_ACCOUNT_ROLE_ARN   = var.mhi_cross_account_role_arn
    EXTERNAL_ID              = var.mhi_external_id
    SECRETS_MANAGER_ENDPOINT = "https://${module.vpc_endpoints.vpc_endpoint_dns_names.secretsmanager}"
    OUTPUT_FORMAT            = "parquet" # MHI prefers Parquet format
  }

  # Additional IAM policy statements for Secrets Manager and S3 access
  # These are specific to MHI export and not part of the base Lambda module
  additional_iam_policy_statements = [
    # Secrets Manager read access for DB credentials
    {
      Sid    = "SecretsManagerReadAccess"
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue",
        "secretsmanager:DescribeSecret"
      ]
      Resource = [
        var.db_credentials_secret_arn
      ]
    },
    # S3 bucket write access for Parquet delivery to MHI (cross-account)
    {
      Sid    = "S3BucketWrite"
      Effect = "Allow"
      Action = [
        "s3:PutObject",
        "s3:PutObjectAcl",
        "s3:GetObject",
        "s3:ListBucket"
      ]
      Resource = [
        "arn:aws:s3:::${var.mhi_s3_bucket_name}",
        "arn:aws:s3:::${var.mhi_s3_bucket_name}/*"
      ]
    },
    # STS AssumeRole permission for cross-account access
    {
      Sid    = "STSAssumeRole"
      Effect = "Allow"
      Action = [
        "sts:AssumeRole"
      ]
      Resource = [
        var.mhi_cross_account_role_arn
      ]
    }
  ]

  # Cross-account role information (passed to Lambda module for documentation)
  cross_account_role_arn = var.mhi_cross_account_role_arn
  external_id            = var.mhi_external_id
}
