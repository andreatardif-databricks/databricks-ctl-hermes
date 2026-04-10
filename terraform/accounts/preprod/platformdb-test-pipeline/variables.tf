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
# MySQL Source Configuration
# ------------------------------------------------------------------------------

variable "mysql_aws_endpoint" {
  description = "RDS endpoint for AWS IAM auth (host:port)"
  type        = string
}

variable "mysql_iam_role_arn" {
  description = "IAM role ARN for Redpanda to assume for RDS IAM auth"
  type        = string
  default     = ""
}

variable "mysql_database" {
  description = "MySQL database name"
  type        = string
}

variable "mysql_dsn_secret_name" {
  description = "Redpanda secret name that contains the MySQL DSN"
  type        = string
  default     = "MYSQL_DSN_PLATFORMDB_TEST"
}

variable "mysql_tables" {
  description = "List of MySQL table names to create CDC pipelines for"
  type        = list(string)
}

variable "mysql_vrd_tables" {
  description = "VRD tables — each gets a dedicated pipeline with its own binlog checkpoint"
  type        = list(string)
}

variable "mysql_non_vrd_tables" {
  description = "Non-VRD tables — all share a single pipeline with a shared binlog checkpoint"
  type        = list(string)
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

variable "aws_access_key_id_secret_name" {
  description = "Redpanda secret name that contains AWS access key ID for S3 output"
  type        = string
  default     = "AWS_ACCESS_KEY_ID_CTL_DEV"
}

variable "aws_secret_access_key_secret_name" {
  description = "Redpanda secret name that contains AWS secret access key for S3 output"
  type        = string
  default     = "AWS_SECRET_ACCESS_KEY_CTL_DEV"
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

variable "redpanda_snapshot_max_batch_size" {
  description = "Max rows per SELECT during initial snapshot — aligning with batching_count minimises MySQL round-trips per parquet file"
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

# ------------------------------------------------------------------------------
# Synthetic Pipeline Configuration
# ------------------------------------------------------------------------------

variable "synthetic_tables" {
  description = "Map of table name to column definitions for synthetic data generation"
  type = map(object({
    columns = list(object({
      name   = string
      type   = optional(string, "enum") # uuid | timestamp | int | raw | enum
      values = optional(list(string), [])
    }))
  }))
  default = {}
}

variable "synthetic_dsn_secret_name" {
  description = "Redpanda secret name that contains the MySQL DSN for synthetic pipeline (native password)"
  type        = string
  default     = "MYSQL_DSN_PLATFORMDB_TEST_SYNTHETIC"
}

variable "synthetic_insert_interval" {
  description = "How often to flush a batch of rows (e.g. '30s', '1m')"
  type        = string
  default     = "30s"
}

variable "synthetic_insert_batch_size" {
  description = "Number of rows to generate and insert per interval"
  type        = number
  default     = 10
}

variable "synthetic_insert_count" {
  description = "Total rows to insert per pipeline (0 = infinite)"
  type        = number
  default     = 0
}
