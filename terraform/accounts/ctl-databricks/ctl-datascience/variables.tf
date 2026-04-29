# terraform/accounts/ctl-databricks/ctl-datascience/variables.tf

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

# ==============================================================================
# SERVING ENDPOINT API ACCESS
# ==============================================================================
# Define service principals that need access to serving endpoints.
# Each entry creates a service principal with OBO token and endpoint permissions.

variable "workspace_name" {
  description = "Databricks workspace name (without region suffix)"
  type        = string
  default     = "ctl-datascience"
}

variable "serving_endpoint_access" {
  description = <<-EOT
    Map of service principals to create for serving endpoint access.
    Key is used as the service principal display name and secret path.
    
    Example:
    {
      guided_simulations = {
        endpoints = ["texter_simulator", "texter_simulator_training"]
        token_comment = "Guided Simulations API access"
      }
    }
  EOT
  type = map(object({
    endpoints              = list(string)
    token_comment          = optional(string, "API access for serving endpoints")
    token_lifetime_seconds = optional(number, 31536000) # 1 year default
    permission_level       = optional(string, "CAN_QUERY")
  }))
  default = {}
}

variable "serving_endpoint_group_permissions" {
  description = <<-EOT
    Map of group permissions to grant on serving endpoints.
    Key is a descriptive name, value contains group name, endpoints, and permission level.
    
    Example:
    {
      data_science_team = {
        group_name = "databricks-ctl-datascience-us-east-1-data-science"
        endpoints = ["guided_simulations_llm"]
        permission_level = "CAN_QUERY"
      }
    }
  EOT
  type = map(object({
    group_name       = string
    endpoints        = list(string)
    permission_level = optional(string, "CAN_QUERY")
  }))
  default = {}
}

# ==============================================================================
# CLUSTER POLICY TAGS
# ==============================================================================

variable "allowed_teams" {
  type        = list(string)
  description = "Allowed values for the 'team' cluster tag"
}

variable "allowed_affiliates" {
  type        = list(string)
  description = "Allowed values for the 'affiliate' cluster tag"
}

variable "allowed_envs" {
  type        = list(string)
  description = "Allowed values for the 'env' cluster tag"
}

variable "allowed_products" {
  type        = list(string)
  description = "Allowed values for the 'product' cluster tag"
}