variable "databricks_account_id" {
  description = "Databricks account ID"
  type        = string
  default     = "2d75495c-f726-4a26-92a0-4d969b1874be"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {
    Project   = "hermes"
    ManagedBy = "terraform"
  }
}