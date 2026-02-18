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
  name         = "${var.project_name}-${var.environment}-${var.aws_region}-redpanda-cluster-state"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-redpanda-cluster-state"
    Purpose = "redpanda-byoc-cluster-state"
  })
}

# S3 bucket for Redpanda cluster management
resource "aws_s3_bucket" "redpanda_management" {
  bucket = "${var.project_name}-${var.environment}-${var.aws_region}-redpanda-management"

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-redpanda-management"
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
  source = "../../../../modules/orchestration/redpanda/resource_group"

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
  source = "../../../../modules/orchestration/redpanda/network"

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
  source = "../../../../modules/orchestration/redpanda/cluster"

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
