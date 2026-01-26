# ==============================================================================
# REDPANDA VARIABLES
# ==============================================================================
# 所有 Redpanda 相關配置的變數定義

# ------------------------------------------------------------------------------
# REDPANDA PROVIDER CREDENTIALS
# ------------------------------------------------------------------------------

variable "redpanda_client_id" {
  description = "Redpanda Cloud API client ID"
  type        = string
  sensitive   = true
}

variable "redpanda_client_secret" {
  description = "Redpanda Cloud API client secret"
  type        = string
  sensitive   = true
}

# ------------------------------------------------------------------------------
# RESOURCE GROUP
# ------------------------------------------------------------------------------

variable "redpanda_resource_group_name" {
  description = "Redpanda 資源群組名稱"
  type        = string
  default     = "chimera-cdc-resource-group"
}

# ------------------------------------------------------------------------------
# NETWORK
# ------------------------------------------------------------------------------

variable "redpanda_network_name" {
  description = "Redpanda 網路名稱"
  type        = string
  default     = "private-network-ctl-chimera-dev-db"
}

variable "redpanda_byovpc_enabled" {
  description = "是否使用 BYOVPC（自帶 VPC）模式"
  type        = bool
  default     = false
}

variable "redpanda_vpc_arn" {
  description = "現有 VPC 的 ARN（BYOVPC 模式需要）"
  type        = string
  default     = null
}

variable "redpanda_private_subnet_arns" {
  description = "私有子網路的 ARN 清單（BYOVPC 模式需要）"
  type        = list(string)
  default     = []
}

variable "redpanda_dynamodb_table_arn" {
  description = "DynamoDB 表格 ARN（BYOVPC 模式需要）"
  type        = string
  default     = null
}

variable "redpanda_management_bucket_arn" {
  description = "管理 S3 bucket ARN（BYOVPC 模式需要）"
  type        = string
  default     = null
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

variable "redpanda_cluster_name" {
  description = "Redpanda 叢集名稱"
  type        = string
  default     = "ctl-chimera-dev-db"
}

variable "redpanda_throughput_tier" {
  description = "叢集吞吐量等級"
  type        = string
  default     = "tier-2-aws-v3-arm"

  validation {
    condition     = can(regex("^tier-[0-9]+-aws", var.redpanda_throughput_tier))
    error_message = "Throughput tier must be in format 'tier-X-aws-vX-xxx'"
  }
}

variable "redpanda_zones" {
  description = "可用區清單"
  type        = list(string)
  default     = ["use1-az1"]

  validation {
    condition     = length(var.redpanda_zones) >= 1 && length(var.redpanda_zones) <= 3
    error_message = "必須提供 1-3 個可用區"
  }
}

variable "redpanda_version" {
  description = "Redpanda 版本"
  type        = string
  default     = "25.3.5"
}

variable "redpanda_allow_deletion" {
  description = "是否允許刪除 Redpanda 資源（生產環境應設為 false）"
  type        = bool
  default     = false
}

# ------------------------------------------------------------------------------
# POSTGRESQL SOURCE
# ------------------------------------------------------------------------------

variable "postgres_dsn" {
  description = "PostgreSQL 連線字串（DSN）"
  type        = string
  sensitive   = true
  # 格式：postgres://username@hostname:port/database?sslmode=require
}

variable "postgres_tables" {
  description = "要監聽的 PostgreSQL 表格清單"
  type        = list(string)
  default     = ["public.messages", "public.conversations"]
}

variable "postgres_slot_name" {
  description = "PostgreSQL 複製槽名稱"
  type        = string
  default     = "redpanda_chimera_cdc_slot"
}

variable "postgres_publication_name" {
  description = "PostgreSQL 發布名稱"
  type        = string
  default     = "redpanda_chimera_pub"
}

variable "postgres_snapshot_mode" {
  description = "快照模式：initial（初始載入）或 never（僅 CDC）"
  type        = string
  default     = "initial"

  validation {
    condition     = contains(["initial", "never"], var.postgres_snapshot_mode)
    error_message = "快照模式必須是 'initial' 或 'never'"
  }
}

variable "postgres_use_iam_auth" {
  description = "是否使用 IAM 認證連接 PostgreSQL"
  type        = bool
  default     = true
}

variable "chimera_cross_account_role_arn" {
  description = "Chimera 跨帳號存取的 IAM Role ARN"
  type        = string
  default     = ""
  # 格式：arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-xxx
}

# ------------------------------------------------------------------------------
# S3 DESTINATION
# ------------------------------------------------------------------------------

variable "redpanda_s3_bucket" {
  description = "S3 目標 bucket 名稱"
  type        = string
}

variable "redpanda_s3_path_prefix" {
  description = "S3 物件路徑前綴"
  type        = string
  default     = "chimera-cdc"
}

variable "redpanda_s3_use_iam_role" {
  description = "是否使用 IAM role 存取 S3（否則使用 access keys）"
  type        = bool
  default     = true
}

variable "redpanda_s3_batching_count" {
  description = "批次寫入 S3 的訊息數量"
  type        = number
  default     = 1000
}

variable "redpanda_s3_batching_period" {
  description = "批次寫入 S3 的時間間隔"
  type        = string
  default     = "60s"
}

variable "redpanda_s3_batching_size" {
  description = "批次寫入 S3 的大小（bytes）"
  type        = number
  default     = 10485760 # 10MB
}

variable "redpanda_service_account_arn" {
  description = "Redpanda 服務帳號 ARN（用於 S3 IAM role assumption）"
  type        = string
  default     = ""
}

variable "redpanda_external_id" {
  description = "Redpanda 外部 ID（用於 IAM role assumption）"
  type        = string
  default     = ""
}

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

variable "redpanda_pipeline_name" {
  description = "Pipeline 顯示名稱"
  type        = string
  default     = "chimera-dev-cdc-to-s3"
}

variable "redpanda_pipeline_state" {
  description = "Pipeline 初始狀態：running 或 stopped"
  type        = string
  default     = "stopped"

  validation {
    condition     = contains(["running", "stopped"], var.redpanda_pipeline_state)
    error_message = "Pipeline 狀態必須是 'running' 或 'stopped'"
  }
}

variable "redpanda_pipeline_memory" {
  description = "Pipeline 記憶體配置"
  type        = string
  default     = "2Gi"
}

variable "redpanda_pipeline_cpu" {
  description = "Pipeline CPU 配置"
  type        = string
  default     = "1000m" # 1 CPU 核心
}

# ------------------------------------------------------------------------------
# SECRETS MANAGEMENT
# ------------------------------------------------------------------------------

variable "store_redpanda_secrets" {
  description = "是否將 Redpanda 憑證儲存在 AWS Secrets Manager"
  type        = bool
  default     = true
}
