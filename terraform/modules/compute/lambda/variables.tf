# ==============================================================================
# COMPUTE MODULE VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# LAMBDA CONFIGURATION
# ==============================================================================

variable "ecr_image_uri" {
  description = "Full Docker image URI from ECR (e.g., account.dkr.ecr.region.amazonaws.com/repo:tag). Use a placeholder initially if image doesn't exist yet."
  type        = string
  default     = "public.ecr.aws/lambda/python:3.12"  # Default to AWS public Lambda Python image
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 300 # 5 minutes
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 512
}

variable "lambda_environment_variables" {
  description = "Additional environment variables for the Lambda function"
  type        = map(string)
  default     = {}
}

variable "log_level" {
  description = "Log level for the Lambda function"
  type        = string
  default     = "INFO"
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 30
}

# ==============================================================================
# VPC CONFIGURATION (OPTIONAL)
# ==============================================================================

variable "vpc_config" {
  description = "VPC configuration for Lambda function (required for database access)"
  type = object({
    subnet_ids         = list(string)
    security_group_ids = list(string)
  })
  default = null
}

# ==============================================================================
# CROSS-ACCOUNT ACCESS CONFIGURATION
# ==============================================================================

variable "cross_account_role_arn" {
  description = "ARN of the cross-account IAM role to assume for database access"
  type        = string
}

variable "external_id" {
  description = "External ID for cross-account role assumption (security credential)"
  type        = string
  sensitive   = true
}
