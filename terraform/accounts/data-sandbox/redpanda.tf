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
      vpc_arn             = local.redpanda_vpc_arn
      private_subnet_arns = local.redpanda_private_subnet_arns
      
      # DynamoDB and S3 resources (not affected by VPC mode)
      dynamodb_table_arn    = var.redpanda_dynamodb_table_arn
      management_bucket_arn = var.redpanda_management_bucket_arn
    }
  }

  timeouts = {
    create = "30m"
    delete = "30m"
  }

  # Dependency: If creating new VPC, ensure VPC is created first
  depends_on = var.redpanda_use_existing_vpc ? [] : [module.redpanda_new_vpc]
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
    postgres_dsn             = var.postgres_dsn
    postgres_tables          = jsonencode(var.postgres_tables)
    postgres_slot_name       = var.postgres_slot_name
    postgres_publication     = var.postgres_publication_name
    postgres_snapshot_mode   = var.postgres_snapshot_mode
    postgres_use_iam_auth    = var.postgres_use_iam_auth
    postgres_aws_region      = var.aws_region
    chimera_cross_account_role = var.chimera_cross_account_role_arn
    chimera_external_id      = var.chimera_external_id
    environment              = var.environment

    # S3 configuration
    s3_bucket           = var.redpanda_s3_bucket
    s3_region           = var.aws_region
    s3_path_prefix      = var.redpanda_s3_path_prefix
    s3_use_iam_role     = var.redpanda_s3_use_iam_role
    s3_batching_count   = var.redpanda_s3_batching_count
    s3_batching_period  = var.redpanda_s3_batching_period
    s3_batching_size    = var.redpanda_s3_batching_size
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
# 5. IAM ROLE FOR S3 ACCESS (Optional)
# ------------------------------------------------------------------------------
# If using IAM role instead of access keys to access S3

resource "aws_iam_role" "redpanda_s3_access" {
  count = var.redpanda_s3_use_iam_role ? 1 : 0

  name = "${var.project_name}-${var.environment}-redpanda-s3-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Redpanda service account must be able to assume this role
          AWS = var.redpanda_service_account_arn
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.redpanda_external_id
          }
        }
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-redpanda-s3-access"
    Purpose = "redpanda-s3-write"
  })
}

resource "aws_iam_role_policy" "redpanda_s3_access" {
  count = var.redpanda_s3_use_iam_role ? 1 : 0

  name = "s3-write-access"
  role = aws_iam_role.redpanda_s3_access[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/${var.redpanda_s3_path_prefix}/*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}"
      }
    ]
  })
}

# ------------------------------------------------------------------------------
# 6. SECRETS MANAGEMENT (Optional)
# ------------------------------------------------------------------------------
# Store Redpanda credentials in AWS Secrets Manager

resource "aws_secretsmanager_secret" "redpanda_credentials" {
  count = var.store_redpanda_secrets ? 1 : 0

  name                    = "${var.project_name}/${var.environment}/redpanda/credentials"
  description             = "Redpanda cluster credentials"
  recovery_window_in_days = 7

  tags = merge(var.common_tags, {
    Name = "redpanda-credentials"
  })
}

resource "aws_secretsmanager_secret_version" "redpanda_credentials" {
  count = var.store_redpanda_secrets ? 1 : 0

  secret_id = aws_secretsmanager_secret.redpanda_credentials[0].id
  secret_string = jsonencode({
    cluster_api_url = module.redpanda_cluster.cluster_api_url
    kafka_brokers   = module.redpanda_cluster.kafka_api.seed_brokers
    pipeline_id     = module.redpanda_postgres_to_s3_pipeline.id
    pipeline_name   = module.redpanda_postgres_to_s3_pipeline.display_name
    s3_bucket       = var.redpanda_s3_bucket
    s3_path_prefix  = var.redpanda_s3_path_prefix
  })
}
