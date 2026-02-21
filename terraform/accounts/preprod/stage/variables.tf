# ==============================================================================
# VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name (dev)"
  type        = string
  default     = "dev"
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

variable "postgres_dsn" {
  description = "PostgreSQL connection string (DSN)"
  type        = string
  sensitive   = true
}

variable "postgres_tables" {
  description = "List of PostgreSQL tables to monitor"
  type        = list(string)
}

variable "postgres_slot_name" {
  description = "PostgreSQL replication slot name"
  type        = string
}

variable "postgres_publication_name" {
  description = "PostgreSQL publication name"
  type        = string
}

variable "postgres_snapshot_mode" {
  description = "Snapshot mode (initial or never)"
  type        = string
  default     = "initial"
}

variable "postgres_use_iam_auth" {
  description = "Whether to use IAM authentication for PostgreSQL"
  type        = bool
  default     = true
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

variable "redpanda_s3_use_iam_role" {
  description = "Whether to use IAM role for S3 access"
  type        = bool
  default     = false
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

variable "redpanda_s3_batching_size" {
  description = "Batching size in bytes"
  type        = number
  default     = 10485760 # 10MB
}

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------

variable "redpanda_pipeline_name" {
  description = "Pipeline display name"
  type        = string
}

variable "redpanda_pipeline_state" {
  description = "Pipeline state (running or stopped)"
  type        = string
  default     = "stopped"
}

variable "redpanda_pipeline_memory" {
  description = "Pipeline memory allocation"
  type        = string
  default     = "2Gi"
}

variable "redpanda_pipeline_cpu" {
  description = "Pipeline CPU allocation"
  type        = string
  default     = "1000m"
}

variable "redpanda_allow_deletion" {
  description = "Whether to allow deletion of Redpanda resources"
  type        = bool
  default     = true
}
