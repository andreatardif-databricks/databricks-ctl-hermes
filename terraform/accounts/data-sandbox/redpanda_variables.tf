# ==============================================================================
# REDPANDA VARIABLES
# ==============================================================================
# All Redpanda-related configuration variable definitions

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
  description = "Redpanda resource group name"
  type        = string
  default     = "chimera-cdc-resource-group"
}

# ------------------------------------------------------------------------------
# NETWORK
# ------------------------------------------------------------------------------
# Note: VPC-related variables have been moved to redpanda_vpc_config.tf
# This section only contains basic configuration variables for the Network Module

variable "redpanda_network_name" {
  description = "Redpanda network name"
  type        = string
  default     = "private-network-ctl-chimera-dev-db"
}

# The following variables are deprecated, replaced by conditional logic in redpanda_vpc_config.tf
# variable "redpanda_byovpc_enabled" - replaced by redpanda_use_existing_vpc
# variable "redpanda_vpc_arn" - automatically calculated by local.redpanda_vpc_arn
# variable "redpanda_private_subnet_arns" - automatically calculated by local.redpanda_private_subnet_arns

variable "redpanda_dynamodb_table_arn" {
  description = "DynamoDB table ARN (required for BYOVPC mode)"
  type        = string
  default     = null
}

variable "redpanda_management_bucket_arn" {
  description = "Management S3 bucket ARN (required for BYOVPC mode)"
  type        = string
  default     = null
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

variable "redpanda_cluster_name" {
  description = "Redpanda cluster name"
  type        = string
  default     = "ctl-chimera-dev-db"
}

variable "redpanda_throughput_tier" {
  description = "Cluster throughput tier"
  type        = string
  default     = "tier-2-aws-v3-arm"

  validation {
    condition     = can(regex("^tier-[0-9]+-aws", var.redpanda_throughput_tier))
    error_message = "Throughput tier must be in format 'tier-X-aws-vX-xxx'"
  }
}

variable "redpanda_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["use1-az1"]

  validation {
    condition     = length(var.redpanda_zones) >= 1 && length(var.redpanda_zones) <= 3
    error_message = "Must provide 1-3 availability zones"
  }
}

variable "redpanda_version" {
  description = "Redpanda version"
  type        = string
  default     = "25.3.5"
}

variable "redpanda_allow_deletion" {
  description = "Whether to allow deletion of Redpanda resources (set to false for production)"
  type        = bool
  default     = false
}

# ------------------------------------------------------------------------------
# POSTGRESQL SOURCE
# ------------------------------------------------------------------------------

variable "postgres_dsn" {
  description = "PostgreSQL connection string (DSN)"
  type        = string
  sensitive   = true
  # Format: postgres://username@hostname:port/database?sslmode=require
}

variable "postgres_tables" {
  description = "List of PostgreSQL tables to monitor"
  type        = list(string)
  default     = ["public.messages", "public.conversations"]
}

variable "postgres_slot_name" {
  description = "PostgreSQL replication slot name"
  type        = string
  default     = "redpanda_chimera_cdc_slot"
}

variable "postgres_publication_name" {
  description = "PostgreSQL publication name"
  type        = string
  default     = "redpanda_chimera_pub"
}

variable "postgres_snapshot_mode" {
  description = "Snapshot mode: initial (initial load) or never (CDC only)"
  type        = string
  default     = "initial"

  validation {
    condition     = contains(["initial", "never"], var.postgres_snapshot_mode)
    error_message = "Snapshot mode must be 'initial' or 'never'"
  }
}

variable "postgres_use_iam_auth" {
  description = "Whether to use IAM authentication to connect to PostgreSQL"
  type        = bool
  default     = true
}

variable "chimera_cross_account_role_arn" {
  description = "Chimera cross-account access IAM Role ARN"
  type        = string
  default     = ""
  # Format: arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-xxx
}

# ------------------------------------------------------------------------------
# S3 DESTINATION
# ------------------------------------------------------------------------------

variable "redpanda_s3_bucket" {
  description = "S3 destination bucket name"
  type        = string
}

variable "redpanda_s3_path_prefix" {
  description = "S3 object path prefix"
  type        = string
  default     = "chimera-cdc"
}

variable "redpanda_s3_use_iam_role" {
  description = "Whether to use IAM role to access S3 (otherwise use access keys)"
  type        = bool
  default     = true
}

variable "redpanda_s3_batching_count" {
  description = "Number of messages per batch write to S3"
  type        = number
  default     = 1000
}

variable "redpanda_s3_batching_period" {
  description = "Time interval for batch writes to S3"
  type        = string
  default     = "60s"
}

variable "redpanda_s3_batching_size" {
  description = "Batch write size to S3 (bytes)"
  type        = number
  default     = 10485760 # 10MB
}

variable "redpanda_service_account_arn" {
  description = "Redpanda service account ARN (for S3 IAM role assumption)"
  type        = string
  default     = ""
}

variable "redpanda_external_id" {
  description = "Redpanda external ID (for IAM role assumption)"
  type        = string
  default     = ""
}

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

variable "redpanda_pipeline_name" {
  description = "Pipeline display name"
  type        = string
  default     = "chimera-dev-cdc-to-s3"
}

variable "redpanda_pipeline_state" {
  description = "Pipeline initial state: running or stopped"
  type        = string
  default     = "stopped"

  validation {
    condition     = contains(["running", "stopped"], var.redpanda_pipeline_state)
    error_message = "Pipeline state must be 'running' or 'stopped'"
  }
}

variable "redpanda_pipeline_memory" {
  description = "Pipeline memory allocation"
  type        = string
  default     = "2Gi"
}

variable "redpanda_pipeline_cpu" {
  description = "Pipeline CPU allocation"
  type        = string
  default     = "1000m" # 1 CPU core
}

# ------------------------------------------------------------------------------
# SECRETS MANAGEMENT
# ------------------------------------------------------------------------------

variable "store_redpanda_secrets" {
  description = "Whether to store Redpanda credentials in AWS Secrets Manager"
  type        = bool
  default     = true
}
