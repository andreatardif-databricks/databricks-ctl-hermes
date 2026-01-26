# ==============================================================================
# REDPANDA CLOUD INFRASTRUCTURE - PostgreSQL CDC to S3
# ==============================================================================
# 完整的 Redpanda 配置，用於從 Chimera PostgreSQL 透過 CDC 串流到 S3
#
# 架構：PostgreSQL (Chimera) → Redpanda Connect Pipeline → S3
# 認證：PostgreSQL IAM Auth + AWS S3 IAM Role
# ==============================================================================

# ------------------------------------------------------------------------------
# PROVIDER CONFIGURATION
# ------------------------------------------------------------------------------
# Redpanda provider 需要在 providers.tf 中配置

# ------------------------------------------------------------------------------
# 1. RESOURCE GROUP（資源群組）
# ------------------------------------------------------------------------------
# 用於組織和管理所有 Redpanda 相關資源的邏輯容器

module "redpanda_resource_group" {
  source = "../../modules/orchestration/redpanda/resource_group"

  name = var.redpanda_resource_group_name

  common_tags = merge(var.common_tags, {
    Component = "redpanda"
    Purpose   = "chimera-cdc"
  })
}

# ------------------------------------------------------------------------------
# 2. NETWORK（網路）
# ------------------------------------------------------------------------------
# 定義 Redpanda 叢集的網路環境（BYOC 模式）

module "redpanda_network" {
  source = "../../modules/orchestration/redpanda/network"

  name              = var.redpanda_network_name
  resource_group_id = module.redpanda_resource_group.id
  cloud_provider    = "aws"
  region            = var.aws_region
  cluster_type      = "byoc" # Bring Your Own Cloud

  # BYOVPC 配置 - 使用現有的 VPC 資源
  customer_managed_resources = var.redpanda_byovpc_enabled ? {
    aws = {
      vpc_arn                = var.redpanda_vpc_arn
      private_subnet_arns    = var.redpanda_private_subnet_arns
      dynamodb_table_arn     = var.redpanda_dynamodb_table_arn
      management_bucket_arn  = var.redpanda_management_bucket_arn
    }
  } : null

  timeouts = {
    create = "30m"
    delete = "30m"
  }
}

# ------------------------------------------------------------------------------
# 3. CLUSTER（叢集）
# ------------------------------------------------------------------------------
# 核心 Redpanda 叢集 - BYOC 模式，私有連線

module "redpanda_cluster" {
  source = "../../modules/orchestration/redpanda/cluster"

  name              = var.redpanda_cluster_name
  resource_group_id = module.redpanda_resource_group.id
  network_id        = module.redpanda_network.id
  cloud_provider    = "aws"
  region            = var.aws_region
  cluster_type      = "byoc"
  connection_type   = "private" # 私有連線
  throughput_tier   = var.redpanda_throughput_tier
  zones             = var.redpanda_zones

  # 刪除保護
  allow_deletion = var.redpanda_allow_deletion

  # Redpanda 版本
  redpanda_version = var.redpanda_version

  # 叢集配置
  cluster_configuration = {
    # Schema Registry 授權
    schema_registry_enable_authorization = true
  }

  # 標籤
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
# 4. PIPELINE（資料管道）- 直接從 PostgreSQL 到 S3
# ------------------------------------------------------------------------------
# PostgreSQL CDC to S3 pipeline（不使用 Kafka Topic）

module "redpanda_postgres_to_s3_pipeline" {
  source = "../../modules/orchestration/redpanda/pipeline"

  display_name    = var.redpanda_pipeline_name
  description     = "Chimera PostgreSQL CDC 到 S3 的資料管道（直接寫入，不經過 Kafka）"
  cluster_api_url = module.redpanda_cluster.cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  # Pipeline 配置 - 使用模板檔案
  config_yaml = templatefile("${path.module}/templates/postgres_cdc_to_s3.yaml", {
    # PostgreSQL 配置
    postgres_dsn             = var.postgres_dsn
    postgres_tables          = jsonencode(var.postgres_tables)
    postgres_slot_name       = var.postgres_slot_name
    postgres_publication     = var.postgres_publication_name
    postgres_snapshot_mode   = var.postgres_snapshot_mode
    postgres_use_iam_auth    = var.postgres_use_iam_auth
    postgres_aws_region      = var.aws_region
    chimera_cross_account_role = var.chimera_cross_account_role_arn
    chimera_external_id      = var.chimera_external_id

    # S3 配置
    s3_bucket           = var.redpanda_s3_bucket
    s3_region           = var.aws_region
    s3_path_prefix      = var.redpanda_s3_path_prefix
    s3_use_iam_role     = var.redpanda_s3_use_iam_role
    s3_batching_count   = var.redpanda_s3_batching_count
    s3_batching_period  = var.redpanda_s3_batching_period
    s3_batching_size    = var.redpanda_s3_batching_size
  })

  # 資源配置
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
# 5. IAM ROLE FOR S3 ACCESS（選用）
# ------------------------------------------------------------------------------
# 如果使用 IAM role 而非 access keys 存取 S3

resource "aws_iam_role" "redpanda_s3_access" {
  count = var.redpanda_s3_use_iam_role ? 1 : 0

  name = "${var.project_name}-${var.environment}-redpanda-s3-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Redpanda 服務帳號需要能夠 assume 這個 role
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
# 6. SECRETS MANAGEMENT（選用）
# ------------------------------------------------------------------------------
# 將 Redpanda 憑證儲存在 AWS Secrets Manager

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
    username        = module.redpanda_pipeline_user.name
    password        = var.redpanda_pipeline_user_password
    topic           = module.redpanda_cdc_topic.name
  })
}
