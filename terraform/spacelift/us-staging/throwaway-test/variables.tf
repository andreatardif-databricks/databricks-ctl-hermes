variable "stack_name" {
  description = "Name of the Spacelift stack"
  type        = string
}

variable "stack_description" {
  description = "Description of the Spacelift stack"
  type        = string
}

variable "repository" {
  description = "GitHub repository"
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
}

variable "autodeploy" {
  description = "Enable automatic deployment"
  type        = bool
  default     = false
}

variable "terraform_version" {
  description = "OpenTofu/Terraform version"
  type        = string
  default     = "1.10.6"
}

variable "worker_pool_id" {
  description = "Worker pool ID"
  type        = string
  default     = null
}

variable "labels" {
  description = "Labels for the stack"
  type        = set(string)
  default     = []
}

variable "create_aws_integration" {
  description = "Whether to create AWS integration"
  type        = bool
  default     = true
}

variable "aws_role_arn" {
  description = "IAM role ARN for Spacelift"
  type        = string
}

variable "space_id" {
  description = "Spacelift space ID"
  type        = string
}

variable "manage_state" {
  description = "Whether Spacelift manages state"
  type        = bool
  default     = false
}
