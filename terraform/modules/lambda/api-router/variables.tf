# ==============================================================================
# LAMBDA API ROUTER MODULE - INPUT VARIABLES
# ==============================================================================

# ------------------------------------------------------------------------------
# Required Variables
# ------------------------------------------------------------------------------

variable "lambda_function_name" {
  description = "Short name for the Lambda function (combined with workspace and service_name)"
  type        = string
}

variable "lambda_handler" {
  description = "Lambda entry point in format: file_name.function_name (e.g., router.main)"
  type        = string
}

variable "lambda_source_dir" {
  description = "Path to directory containing Lambda source code"
  type        = string
}

variable "service_name" {
  description = "Service name for naming and tagging (e.g., serving_endpoint)"
  type        = string
}

variable "workspace" {
  description = "Short workspace identifier (e.g., ctl-dev)"
  type        = string
}

variable "workspace_name" {
  description = "Full workspace name (e.g., ctl-dev-us-east-1)"
  type        = string
}

variable "environment" {
  description = "Environment (e.g., dev, stg, prod)"
  type        = string
}

variable "customer" {
  description = "Customer identifier (e.g., ctl)"
  type        = string
}

variable "region" {
  description = "AWS region (e.g., us-east-1)"
  type        = string
}

# ------------------------------------------------------------------------------
# Optional Variables - Lambda Configuration
# ------------------------------------------------------------------------------

variable "lambda_runtime" {
  description = "Lambda runtime (e.g., python3.8, python3.11)"
  type        = string
  default     = "python3.8"
}

variable "lambda_timeout" {
  description = "Lambda timeout in seconds"
  type        = number
  default     = 300
}

variable "lambda_memory_size" {
  description = "Lambda memory size in MB"
  type        = number
  default     = 128
}

variable "lambda_env_variables" {
  description = "Environment variables for the Lambda function"
  type        = map(string)
  default     = {}
}

variable "lambda_layer_arns" {
  description = "List of Lambda layer ARNs to attach"
  type        = list(string)
  default     = []
}

# ------------------------------------------------------------------------------
# Optional Variables - Function URL
# ------------------------------------------------------------------------------

variable "create_function_url" {
  description = "Whether to create a Lambda Function URL (public HTTPS endpoint)"
  type        = bool
  default     = false
}

variable "cors_allow_origins" {
  description = "Allowed origins for CORS"
  type        = list(string)
  default     = ["*"]
}

variable "cors_allow_methods" {
  description = "Allowed HTTP methods for CORS"
  type        = list(string)
  default     = ["POST", "GET"]
}

variable "cors_allow_headers" {
  description = "Allowed headers for CORS"
  type        = list(string)
  default     = ["*"]
}

# ------------------------------------------------------------------------------
# Optional Variables - IAM Permissions
# ------------------------------------------------------------------------------

variable "ssm_parameter_arns" {
  description = "List of SSM Parameter ARNs the Lambda can read"
  type        = list(string)
  default     = []
}

variable "secret_manager_arns" {
  description = "List of Secrets Manager secret ARNs the Lambda can read"
  type        = list(string)
  default     = []
}

variable "lambda_invoke_arns" {
  description = "List of Lambda function ARNs this Lambda can invoke"
  type        = list(string)
  default     = []
}

variable "additional_policy_statements" {
  description = "Additional IAM policy statements to attach to the Lambda role"
  type = list(object({
    Sid       = optional(string)
    Effect    = string
    Actions   = list(string)
    Resources = list(string)
  }))
  default = []
}

# ------------------------------------------------------------------------------
# Optional Variables - Tags
# ------------------------------------------------------------------------------

variable "custom_tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}
