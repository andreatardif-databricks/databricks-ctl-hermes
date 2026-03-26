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
  default     = "prod"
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
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------

variable "postgres_aws_endpoint" {
  description = "RDS endpoint for AWS IAM auth (host:port)"
  type        = string
}

variable "postgres_iam_role_arn" {
  description = "IAM role ARN for Redpanda to assume for RDS access"
  type        = string
}

variable "postgres_tables" {
  description = "List of PostgreSQL table names to create CDC pipelines for"
  type        = list(string)
}

variable "postgres_slot_name_prefix" {
  description = "Prefix for PostgreSQL replication slot names (per-table slot = prefix_tablename)"
  type        = string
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

variable "redpanda_s3_batching_count" {
  description = "Number of messages per batch"
  type        = number
  default     = 1000
}

variable "redpanda_s3_batching_period" {
  description = "Batching period (e.g., '60s')"
  type        = string
  default     = "60s"
}

variable "redpanda_s3_batching_byte_size" {
  description = "Max in-memory batch size in bytes before an early flush (memory safety valve for wide-row tables)"
  type        = number
  default     = 134217728 # 128 MB
}

variable "redpanda_snapshot_batch_size" {
  description = "Max rows per SELECT during initial snapshot — aligning with batching_count minimises round-trips per file"
  type        = number
  default     = 5000
}

variable "redpanda_checkpoint_limit" {
  description = "Max in-flight messages before checkpoint blocks (should be > batching_count)"
  type        = number
  default     = 4096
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
