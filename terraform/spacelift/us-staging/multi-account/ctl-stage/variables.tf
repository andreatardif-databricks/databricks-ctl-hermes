# terraform/spacelift/us-staging/ctl-stage/variables.tf

variable "stack_name" {
  description = "Name of the Spacelift stack"
  type        = string
  default     = "hermes-us-staging-ctl-stage"
}

variable "stack_description" {
  description = "Description of the Spacelift stack"
  type        = string
  default     = "CTL-Stage Databricks workspace in us-staging account"
}

variable "repository" {
  description = "GitHub repository in the format 'owner/repo'"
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
  default     = "terraform/accounts/us-staging/ctl-stage"
}

variable "autodeploy" {
  description = "Enable automatic deployment on push to tracked branch"
  type        = bool
  default     = false
}

variable "terraform_version" {
  description = "OpenTofu/Terraform version to use"
  type        = string
  default     = "1.10.6"
}

variable "worker_pool_id" {
  description = "ID of the worker pool to use (optional)"
  type        = string
  default     = null
}

variable "labels" {
  description = "Labels to apply to the stack"
  type        = set(string)
  default     = ["hermes", "us-staging", "ctl-stage-us-east-1", "databricks", "terraform"]
}

variable "create_aws_integration" {
  description = "Whether to create AWS integration for the stack"
  type        = bool
  default     = true
}

variable "aws_role_arn" {
  description = "ARN of the IAM role that Spacelift should assume in us-staging"
  type        = string
  default     = "arn:aws:iam::092841053073:role/hermes-us-staging-spacelift-deploy"
}

variable "create_ctl_databricks_integration" {
  description = "Whether to create AWS integration for ctl-databricks account (for reading secrets)"
  type        = bool
  default     = true
}

variable "ctl_databricks_role_arn" {
  description = "ARN of the IAM role that Spacelift should assume in ctl-databricks"
  type        = string
  default     = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy"
}

variable "space_id" {
  description = "ID of the Spacelift space to create resources in"
  type        = string
  default     = "DataEng"
}

variable "manage_state" {
  description = "Whether Spacelift should manage the Terraform state for this stack"
  type        = bool
  default     = false
}

variable "shared_infrastructure_stack_id" {
  description = "ID of the shared-infrastructure Spacelift stack that this depends on"
  type        = string
  # This will be populated after shared-infrastructure stack is created
}
