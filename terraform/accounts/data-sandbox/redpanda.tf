# ==============================================================================
# REDPANDA CLOUD INFRASTRUCTURE - PostgreSQL CDC to S3
# ==============================================================================
# Complete Redpanda configuration for streaming CDC from Chimera PostgreSQL to S3
#
# Architecture: PostgreSQL (Chimera) → Redpanda Connect Pipeline → S3
# Authentication: PostgreSQL IAM Auth + AWS S3 IAM Role
# ==============================================================================

# ------------------------------------------------------------------------------
# PROVIDER CONFIGURATION
# ------------------------------------------------------------------------------
# Redpanda provider must be configured in providers.tf

# ------------------------------------------------------------------------------
# 0. BYOC REQUIRED RESOURCES
# ------------------------------------------------------------------------------
# DynamoDB table and S3 bucket required by Redpanda for BYOC cluster management

# DynamoDB table for Redpanda cluster state management
resource "aws_dynamodb_table" "redpanda_cluster_state" {
  name         = "${var.project_name}-${var.environment}-redpanda-cluster-state"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-redpanda-cluster-state"
    Purpose = "redpanda-byoc-cluster-state"
  })
}

# S3 bucket for Redpanda cluster management
resource "aws_s3_bucket" "redpanda_management" {
  bucket = "${var.project_name}-${var.environment}-redpanda-management"

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-redpanda-management"
    Purpose = "redpanda-byoc-management"
  })
}

resource "aws_s3_bucket_versioning" "redpanda_management" {
  bucket = aws_s3_bucket.redpanda_management.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "redpanda_management" {
  bucket = aws_s3_bucket.redpanda_management.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# ------------------------------------------------------------------------------
# 1. RESOURCE GROUP
# ------------------------------------------------------------------------------
# Logical container for organizing and managing all Redpanda-related resources

module "redpanda_resource_group" {
  source = "../../modules/orchestration/redpanda/resource_group"

  name = var.redpanda_resource_group_name

  common_tags = merge(var.common_tags, {
    Component = "redpanda"
    Purpose   = "chimera-cdc"
  })
}

# ------------------------------------------------------------------------------
# 2. NETWORK
# ------------------------------------------------------------------------------
# Define the network environment for Redpanda cluster (BYOC mode)
# VPC configuration is centrally managed by redpanda_vpc_config.tf

module "redpanda_network" {
  source = "../../modules/orchestration/redpanda/network"

  name              = var.redpanda_network_name
  resource_group_id = module.redpanda_resource_group.id
  cloud_provider    = "aws"
  region            = var.aws_region
  cluster_type      = "byoc" # Bring Your Own Cloud

  # BYOVPC configuration - Using unified VPC config (from redpanda_vpc_config.tf)
  customer_managed_resources = {
    aws = {
      # VPC and Subnet ARNs automatically retrieved from redpanda_vpc_config.tf locals
      vpc = {
        arn = local.redpanda_vpc_arn
      }
      private_subnets = {
        arns = local.redpanda_private_subnet_arns
      }

      # DynamoDB and S3 resources created by Terraform for BYOC management
      dynamodb_table = {
        arn = aws_dynamodb_table.redpanda_cluster_state.arn
      }
      management_bucket = {
        arn = aws_s3_bucket.redpanda_management.arn
      }
    }
  }

  timeouts = {
    create = "30m"
    delete = "30m"
  }

  depends_on = [
    aws_dynamodb_table.redpanda_cluster_state,
    aws_s3_bucket.redpanda_management
  ]
}

# ------------------------------------------------------------------------------
# 3. CLUSTER
# ------------------------------------------------------------------------------
# Core Redpanda cluster - BYOC mode with private connection

module "redpanda_cluster" {
  source = "../../modules/orchestration/redpanda/cluster"

  name              = var.redpanda_cluster_name
  resource_group_id = module.redpanda_resource_group.id
  network_id        = module.redpanda_network.id
  cloud_provider    = "aws"
  region            = var.aws_region
  cluster_type      = "byoc"
  connection_type   = "private" # Private connection
  throughput_tier   = var.redpanda_throughput_tier
  zones             = var.redpanda_zones

  # Deletion protection
  allow_deletion = var.redpanda_allow_deletion

  # Redpanda version
  redpanda_version = var.redpanda_version

  # Tags
  tags = merge(var.common_tags, {
    Name        = var.redpanda_cluster_name
    Environment = var.environment
    Purpose     = "chimera-cdc-to-s3"
  })

  timeouts = {
    create = "60m"
    update = "30m"
    delete = "30m"
  }
}

# ------------------------------------------------------------------------------
# 4. PIPELINE - PostgreSQL to S3 Direct Pipeline
# ------------------------------------------------------------------------------
# PostgreSQL CDC to S3 pipeline (no Kafka Topic intermediary)

module "redpanda_postgres_to_s3_pipeline" {
  source = "../../modules/orchestration/redpanda/pipeline"

  display_name    = var.redpanda_pipeline_name
  description     = "Chimera PostgreSQL CDC to S3 pipeline (direct write, no Kafka)"
  cluster_api_url = module.redpanda_cluster.cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  # Pipeline configuration - Using template file
  config_yaml = templatefile("${path.module}/templates/postgres_cdc_to_s3.yaml", {
    # PostgreSQL configuration
    postgres_dsn               = var.postgres_dsn
    postgres_tables            = jsonencode(var.postgres_tables)
    postgres_slot_name         = var.postgres_slot_name
    postgres_publication       = var.postgres_publication_name
    postgres_snapshot_mode     = var.postgres_snapshot_mode
    postgres_use_iam_auth      = var.postgres_use_iam_auth
    postgres_aws_region        = var.aws_region
    chimera_cross_account_role = var.chimera_cross_account_role_arn
    chimera_external_id        = var.chimera_external_id
    environment                = var.environment

    # Pipeline metadata
    redpanda_pipeline_name = var.redpanda_pipeline_name

    # S3 configuration
    s3_bucket          = var.redpanda_s3_bucket
    s3_region          = var.aws_region
    s3_path_prefix     = var.redpanda_s3_path_prefix
    s3_use_iam_role    = var.redpanda_s3_use_iam_role
    s3_role_arn        = module.redpanda_s3_access_role.role_arn
    s3_batching_count  = var.redpanda_s3_batching_count
    s3_batching_period = var.redpanda_s3_batching_period
    s3_batching_size   = var.redpanda_s3_batching_size
  })

  # Resource configuration
  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "postgresql-chimera"
    Destination = "s3"
    Pipeline    = "cdc"
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }
}

# ------------------------------------------------------------------------------
# 5. IAM ROLE FOR S3 ACCESS
# ------------------------------------------------------------------------------
# IAM role with S3 policy automatically attached
# Pipeline will assume this role for S3 access (fully automated, no manual steps)

# Create S3 access policy
module "redpanda_s3_access_policy" {
  source = "../../modules/iam/policy"

  name        = "${var.project_name}-${var.environment}-redpanda-s3-access"
  description = "Allow Redpanda pipeline to write CDC data to S3"
  path        = "/service-policies/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}"
      },
      {
        Sid    = "ReadWriteObjects"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/${var.redpanda_s3_path_prefix}*"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}

# Create IAM role with trust policy for Redpanda BYOC
module "redpanda_s3_access_role" {
  source = "../../modules/iam/role"

  name = "${var.project_name}-${var.environment}-redpanda-s3-access"
  path = "/service-roles/"

  # Trust policy: Allow Redpanda-managed roles to assume this role
  # The Redpanda cluster creates IAM roles with pattern: redpanda-cloud-storage-manager-*
  # We need to allow those roles to assume our custom role
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRedpandaRoleAssumption"
        Effect = "Allow"
        Principal = {
          # Allow any role in this account that Redpanda creates
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringLike = {
            "aws:PrincipalArn" = [
              "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/redpanda-*",
              "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.project_name}-${var.environment}-redpanda-*"
            ]
          }
        }
      },
      {
        Sid    = "AllowRedpandaServicePrincipal"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  # Attach S3 access policy to role
  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.arn
  }

  tags = merge(var.common_tags, {
    Name    = "redpanda-s3-access-role"
    Purpose = "redpanda-cdc-s3-write"
    Cluster = var.redpanda_cluster_name
  })
}

# Note: aws_caller_identity data source is defined in data.tf
