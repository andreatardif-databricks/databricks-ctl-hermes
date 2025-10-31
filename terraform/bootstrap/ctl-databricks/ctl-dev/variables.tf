# ==============================================================================
# CTL-DEV GITHUB ACTIONS VARIABLES
# ==============================================================================

variable "service_display_name" {
  description = "Display name for the Databricks Service Principal"
  type        = string
  default     = "github-actions"
}

variable "workspace_id" {
  description = "Databricks workspace identifier (e.g., ctl-dev, ctl-staging, ctl-prod)"
  type        = string
  default     = "ctl-dev"
}

# NOTE: databricks_host and databricks_token are now read from AWS Secrets Manager
# See secrets.tf for the data source configuration
# Secret name: databricks/workspace-tf-tokens/{workspace_id}-{region}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    ServiceDisplayName = "github-actions"
    ManagedBy = "terraform"
  }
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "hermes"
}
