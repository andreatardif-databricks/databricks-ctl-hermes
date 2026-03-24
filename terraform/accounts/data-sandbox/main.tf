# ==============================================================================
# Chimera Cross-Account Database Access Infrastructure
# This configuration sets up the necessary IAM infrastructure for secure
# cross-account access to the Chimera database from the data-sandbox account.
# IAM Module - Cross-account roles and policies for Chimera database access
module "chimera_iam" {
  source = "../../modules/iam/chimera"

  # Chimera Cross-Account Database Access
  chimera_account_id  = var.chimera_account_id
  chimera_environment = var.chimera_environment
  chimera_external_id = var.chimera_external_id

  common_tags = var.common_tags
}

# Database connection module for chimera access
module "chimera_database" {
  source = "../../modules/database"

  chimera_account_id  = var.chimera_account_id
  chimera_environment = var.chimera_environment
  database_name       = var.chimera_database_name
  database_user       = var.chimera_database_user
  region              = var.aws_region
  chimera_external_id = var.chimera_external_id
  common_tags         = var.common_tags
}

# REMOVED: estuary_vpc (PR 1/2 - DATA-1903)
# VPC 10.0.0.0/16 removed to resolve P1 CIDR conflict with us-primary production (DATA-1850).
# Estuary has been inactive since late 2025. Saves ~$100/mo in idle NAT gateways.

# REMOVED: estuary_to_default_vpc_peering (PR 1/2 - DATA-1903)
# VPC peering depended on estuary_vpc, removed alongside it.

# ==============================================================================
# EC2 INSTANCE - Chimera Dev Ingest Dry Run
# ==============================================================================
# EC2 instance for testing Chimera database ingest dry run milestone
# Uses the generic ec2 module with Chimera-specific user data template and IAM policy

locals {
  chimera_cross_account_role_arn = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"

  # Render the user data template in this module's context to ensure proper path resolution
  chimera_dry_run_config = templatefile("${path.module}/../../../templates/chimera/db_connect.sh.tpl", {
    project_name              = var.project_name
    environment               = var.environment
    aws_region                = var.aws_region
    chimera_account_id        = var.chimera_account_id
    chimera_environment       = var.chimera_environment
    chimera_db_endpoint       = var.chimera_db_endpoint
    chimera_db_name           = var.chimera_database_name
    chimera_db_user           = var.chimera_database_user
    chimera_external_id       = var.chimera_external_id
    cross_account_role_arn    = local.chimera_cross_account_role_arn
    install_jmeter            = true
    enable_password_auth      = true
    password_auth_secret_name = var.jmeter_chimera_secret_name
    password_auth_db_user     = var.jmeter_chimera_db_user
  })
}

# REMOVED: chimera_dev_ingest_dry_run EC2 instance (PR 2/3)
# Temporary test instance for Chimera ingest pipeline testing, removed due to
# security finding (SSH open to 0.0.0.0/0).

# REMOVED: chimera_transit_gateway (PR 1/2 - DATA-1903)
# TGW attachment depended on estuary_vpc, removed alongside it. Saves ~$36/mo.
# Can be re-created with a non-conflicting CIDR if network access is needed again.

# S3 Storage Module for Estuary data
module "estuary_storage" {
  source = "../../modules/storage"

  bucket_name = "${var.project_name}-${var.environment}-estuary-data"
  common_tags = var.common_tags
}

# OIDC Module for Estuary web identity federation
module "estuary_oidc" {
  source = "../../modules/oidc/estuary"

  estuary_oidc_issuer_url  = var.estuary_oidc_issuer_url
  estuary_oidc_thumbprints = var.estuary_oidc_thumbprints
  common_tags              = var.common_tags
}

# REMOVED: estuary_iam (PR 1/2 - DATA-1903)
# Estuary IAM depended on estuary_vpc.vpc_arn, removed alongside it.
# estuary_oidc and estuary_storage kept for follow-up cleanup (PR 2/2).

# ==============================================================================
# LAMBDA INFRASTRUCTURE - Chimera CDC Reader
# ==============================================================================

# ECR Repository for Chimera CDC Reader Lambda
module "chimera_cdc_reader_ecr" {
  source = "../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  repository_name = "chimera-cdc-reader"

  # Image scanning and lifecycle
  scan_on_push                    = true
  enable_default_lifecycle_policy = true
  max_image_count                 = 10
  untagged_image_expiration_days  = 7

  common_tags = var.common_tags
}

# Lambda Function - Chimera CDC Reader
module "chimera_cdc_reader_lambda" {
  source = "../../modules/compute/lambda"

  # Ensure ECR repository is created first
  depends_on = [module.chimera_cdc_reader_ecr]

  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  common_tags  = var.common_tags

  # ECR image URI (will be updated by GitHub Actions)
  # NOTE: On first apply, this image may not exist yet.
  # You must push an initial image before creating the Lambda, OR
  # temporarily use a placeholder like "public.ecr.aws/lambda/python:3.12"
  ecr_image_uri = "${module.chimera_cdc_reader_ecr.repository_url}:latest"

  # Lambda configuration
  lambda_timeout     = 300 # 5 minutes
  lambda_memory_size = 512 # MB
  log_retention_days = 30
  log_level          = "INFO"

  # Cross-account access configuration
  cross_account_role_arn = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
  external_id            = var.chimera_external_id

  # Environment variables for database connection
  lambda_environment_variables = {
    CROSS_ACCOUNT_ROLE_ARN = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
    EXTERNAL_ID            = var.chimera_external_id
    DB_ENDPOINT            = var.chimera_db_endpoint
    DB_PORT                = "5432"
    DB_NAME                = var.chimera_database_name
    DB_USER                = var.chimera_database_user
  }

  # Optional: VPC configuration for database access
  # Uncomment when ready to connect to database
  # vpc_config = {
  #   subnet_ids         = module.estuary_vpc.private_subnet_ids
  #   security_group_ids = [module.estuary_vpc.security_group_id]
  # }
}

# REMOVED: jmeter_ec2 EC2 instance (PR 3/3)
# Temporary load testing instance for Aurora PostgreSQL, idle since Oct 2025.
# Removed due to security finding (SSH open to 0.0.0.0/0).

# ==============================================================================
# REDPANDA S3 INGESTION INFRASTRUCTURE
# ==============================================================================

# IAM user for Redpanda S3 access
# Access keys are automatically stored in AWS Secrets Manager
module "redpanda_s3_ingest_user" {
  source = "../../modules/iam/user"

  name = "redpanda-s3-ingest"
  path = "/service-accounts/"

  # Inline policy for S3 access
  inline_policies = {
    s3-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Effect = "Allow"
          Action = [
            "s3:PutObject",
            "s3:PutObjectTagging",
            "s3:DeleteObject",
            "s3:GetObject"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  # Secrets configuration
  secret_path                    = "redpanda"
  secret_recovery_window_in_days = 7

  tags = merge(var.common_tags, {
    Name    = "redpanda-s3-ingest"
    Purpose = "redpanda-s3-access"
    Project = "redpanda"
  })
}

# S3 bucket for Redpanda data ingestion with cross-account read access
# for external contractors Databricks workspace
module "redpanda_ingest_bucket" {
  source = "../../modules/storage"

  bucket_name         = "redpanda-ingest-raw"
  enable_versioning   = false # Match DMS pattern
  sse_algorithm       = "AES256"
  block_public_access = true

  # Bucket policy with cross-account read access for external contractors and Unity Catalog
  # Note: Redpanda write access is granted via IAM role inline policy, not bucket policy
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow external contractors instance profile to list bucket (cross-account)
      {
        Sid    = "AllowExternalContractorsListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow external contractors instance profile to read objects (cross-account)
      {
        Sid    = "AllowExternalContractorsReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      },
      # Allow Unity Catalog storage credential role to list bucket (cross-account)
      {
        Sid    = "AllowUnityCatalogListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow Unity Catalog storage credential role to read objects (cross-account)
      {
        Sid    = "AllowUnityCatalogReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      }
    ]
  })

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-data-ingestion"
    Project = "redpanda"
  })

  bucket_tags = {
    Name        = "Redpanda Ingest Raw Bucket"
    Description = "S3 bucket for Redpanda data ingestion from data-sandbox account"
  }
}
