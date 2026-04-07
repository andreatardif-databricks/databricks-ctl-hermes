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
  description = "Workspace name (e.g. ctl-dev, ctl-prod)"
  type        = string
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
}

# ------------------------------------------------------------------------------
# S3 Configuration
# ------------------------------------------------------------------------------

variable "redpanda_s3_bucket" {
  description = "S3 bucket name for Alchemer data"
  type        = string
}

variable "redpanda_s3_path_prefix" {
  description = "S3 path prefix for Alchemer data (e.g. 'ctl-dev-cdc/')"
  type        = string
}

# ------------------------------------------------------------------------------
# Redpanda Secret Names
# Names as registered in Redpanda's secret store (referenced as ${secrets.NAME})
# ------------------------------------------------------------------------------

variable "redpanda_s3_access_key_id_secret_name" {
  description = "Redpanda secret name for the AWS S3 access key ID"
  type        = string
  default     = "AWS_ACCESS_KEY_ID_CTL_DEV"
}

variable "redpanda_s3_secret_access_key_secret_name" {
  description = "Redpanda secret name for the AWS S3 secret access key"
  type        = string
  default     = "AWS_SECRET_ACCESS_KEY_CTL_DEV"
}

variable "alchemer_api_key_id_secret_name" {
  description = "Redpanda secret name for the Alchemer API key ID"
  type        = string
  default     = "ALCHEMER_API_KEY_ID"
}

variable "alchemer_api_key_secret_secret_name" {
  description = "Redpanda secret name for the Alchemer API key secret"
  type        = string
  default     = "ALCHEMER_API_KEY_SECRET"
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
