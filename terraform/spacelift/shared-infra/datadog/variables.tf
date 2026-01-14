variable "stack_name" {
  description = "Name of the Spacelift stack"
  type        = string
  default     = "hermes-datadog"
}

variable "stack_description" {
  description = "Description of the Spacelift stack"
  type        = string
  default     = "Datadog configuration - log indexes and RBAC roles"
}

variable "repository" {
  description = "GitHub repository name"
  type        = string
  default     = "hermes"
}

variable "branch" {
  description = "Git branch to track"
  type        = string
  default     = "main"
}

variable "project_root" {
  description = "Path to the Terraform root module in the repository"
  type        = string
  default     = "terraform/datadog"
}

variable "autodeploy" {
  description = "Enable automatic deployment on push to tracked branch"
  type        = bool
  default     = false
}

variable "terraform_version" {
  description = "OpenTofu version to use"
  type        = string
  default     = "1.10.6"
}

variable "worker_pool_id" {
  description = "ID of the worker pool to use"
  type        = string
  default     = null
}

variable "labels" {
  description = "Labels to apply to the stack"
  type        = set(string)
  default     = ["hermes", "datadog", "shared-infra"]
}

variable "create_aws_integration" {
  description = "Whether to create AWS integration for S3 state access"
  type        = bool
  default     = true
}

variable "aws_role_arn" {
  description = "ARN of the IAM role for S3 state bucket access (shared-infra account)"
  type        = string
}

variable "space_id" {
  description = "ID of the Spacelift space"
  type        = string
}

# Datadog credentials - sensitive
# Set via TF_VAR_datadog_api_key and TF_VAR_datadog_app_key environment variables
variable "datadog_api_key" {
  description = "Datadog API key (set via TF_VAR_datadog_api_key)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "datadog_app_key" {
  description = "Datadog APP key (set via TF_VAR_datadog_app_key)"
  type        = string
  sensitive   = true
  default     = ""
}
