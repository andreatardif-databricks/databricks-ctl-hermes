# ==============================================================================
# VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "preprod"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "workspace" {
  description = "Workspace name"
  type        = string
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
}

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------

variable "redpanda_s3_bucket" {
  description = "S3 bucket name for CDC data"
  type        = string
}

variable "redpanda_s3_path_prefix" {
  description = "S3 path prefix for CDC data"
  type        = string
}

# ------------------------------------------------------------------------------
# MySQL Source Configuration (used for checkpoint key generation)
# ------------------------------------------------------------------------------

variable "mysql_aws_endpoint" {
  description = "RDS endpoint for AWS IAM auth (host:port)"
  type        = string
}

variable "mysql_iam_role_arn" {
  description = "IAM role ARN for Redpanda to assume for RDS IAM auth (cross-account role in us-staging)"
  type        = string
}

variable "mysql_database" {
  description = "MySQL database name"
  type        = string
}

variable "mysql_dsn_secret_name" {
  description = "Redpanda secret name that contains the MySQL DSN"
  type        = string
}

variable "platformdb_vrd_tables" {
  description = "VRD tables: each gets a dedicated pipeline with independent binlog checkpoint (requires Private AI scrubbing)"
  type        = list(string)
  default     = []
}

variable "platformdb_non_vrd_tables" {
  description = "Non-VRD tables: all share one pipeline with a single binlog checkpoint"
  type        = list(string)
  default     = []
}

# ------------------------------------------------------------------------------
# S3 Credentials (Redpanda secret store key names)
# ------------------------------------------------------------------------------

variable "aws_access_key_id_secret_name" {
  description = "Redpanda secret name that contains AWS access key ID for S3 output"
  type        = string
}

variable "aws_secret_access_key_secret_name" {
  description = "Redpanda secret name that contains AWS secret access key for S3 output"
  type        = string
}

variable "redpanda_s3_batching_count" {
  description = "Number of messages per batch"
  type        = number
  default     = 50000
}

variable "redpanda_s3_batching_period" {
  description = "Batching period (e.g., '60s')"
  type        = string
  default     = "60s"
}

variable "redpanda_s3_batching_byte_size" {
  description = "Max in-memory batch size in bytes before an early flush"
  type        = number
  default     = 134217728 # 128 MB
}

variable "redpanda_snapshot_max_batch_size" {
  description = "Max rows per SELECT during initial snapshot"
  type        = number
  default     = 50000
}

variable "redpanda_checkpoint_limit" {
  description = "Max in-flight messages before checkpoint blocks (should be > batching_count)"
  type        = number
  default     = 75000
}

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------

variable "redpanda_pipeline_state" {
  description = "Pipeline state (running or stopped)"
  type        = string
  default     = "stopped"
}

variable "redpanda_pipeline_memory" {
  description = "Pipeline memory allocation"
  type        = string
  default     = "2G"
}

variable "redpanda_pipeline_cpu" {
  description = "Pipeline CPU allocation"
  type        = string
  default     = "1"
}

variable "redpanda_allow_deletion" {
  description = "Whether to allow deletion of Redpanda resources"
  type        = bool
  default     = true
}
