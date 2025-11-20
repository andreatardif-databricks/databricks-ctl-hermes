# terraform/accounts/ctl-databricks/research-impact-backup/variables.tf

variable "aws_region" {
  type        = string
  description = "AWS region for resources"
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "Name of the S3 bucket for Research & Impact backups"
  default     = "ctl-databricks-research-impact-backup"
}

variable "databricks_instance_profile_arn" {
  type        = string
  description = "ARN of the Databricks instance profile role for write access to backup bucket"
}

variable "common_tags" {
  type        = map(string)
  description = "Common tags to apply to all resources"
  default = {
    Project     = "hermes"
    Environment = "ctl-databricks"
    ManagedBy   = "terraform"
  }
}
