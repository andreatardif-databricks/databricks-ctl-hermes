# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "name" {
  description = "Name of the Spacelift stack"
  type        = string
}

variable "space_id" {
  description = "ID of the Spacelift space"
  type        = string
}

variable "repository" {
  description = "GitHub repository name"
  type        = string
}

variable "project_root" {
  description = "Path to the Terraform root module in the repository"
  type        = string
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "description" {
  description = "Description of the Spacelift stack"
  type        = string
  default     = ""
}

variable "branch" {
  description = "Git branch to track"
  type        = string
  default     = "main"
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

variable "terraform_workflow_tool" {
  description = "Workflow tool to use (OPEN_TOFU or TERRAFORM)"
  type        = string
  default     = "OPEN_TOFU"
}

variable "worker_pool_id" {
  description = "ID of the worker pool to use (null for public pool)"
  type        = string
  default     = null
}

variable "manage_state" {
  description = "Whether Spacelift should manage the Terraform state"
  type        = bool
  default     = false
}

variable "labels" {
  description = "Labels to apply to the stack"
  type        = set(string)
  default     = []
}

variable "additional_project_globs" {
  description = "Additional paths to watch for changes"
  type        = list(string)
  default     = ["terraform/modules/**"]
}

# ==============================================================================
# AWS INTEGRATION
# ==============================================================================

variable "aws_integration" {
  description = "AWS integration configuration"
  type = object({
    enabled          = bool
    role_arn         = optional(string, "")
    duration_seconds = optional(number, 900)
  })
  default = {
    enabled          = false
    role_arn         = ""
    duration_seconds = 900
  }
}

# ==============================================================================
# ENVIRONMENT VARIABLES
# ==============================================================================

variable "environment_variables" {
  description = "Environment variables to set on the stack"
  type = map(object({
    value     = string
    sensitive = optional(bool, false)
  }))
  default = {}
}
