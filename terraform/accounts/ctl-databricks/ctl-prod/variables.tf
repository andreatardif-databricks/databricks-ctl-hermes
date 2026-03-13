# ==============================================================================
# AWS CONFIGURATION
# ==============================================================================

variable "aws_region" {
  type        = string
  description = "AWS region"
}

# ==============================================================================
# DATABRICKS CONFIGURATION
# ==============================================================================

variable "customer" {
  type        = string
  description = "Customer name (e.g., ctl)"
}

variable "environment" {
  type        = string
  description = "Environment name (e.g., prod)"
}

variable "region" {
  type        = string
  description = "AWS region for naming conventions"
}

variable "workspace_name" {
  type        = string
  description = "Full workspace name (e.g., ctl-prod-us-east-1)"
}

variable "workspace" {
  type        = string
  description = "Short workspace name (e.g., ctl-prod)"
}

variable "workspace_id" {
  type        = string
  description = "Databricks workspace ID"
}

variable "databricks_host" {
  type        = string
  description = "Databricks workspace host (e.g., dbc-xxx.cloud.databricks.com)"
}

variable "databricks_account_id" {
  type        = string
  description = "Databricks account ID (UUID format)"
}

# ==============================================================================
# DATABRICKS SERVICE PRINCIPAL CONFIGURATION
# ==============================================================================

variable "add_to_pat_group" {
  type        = bool
  description = "Whether to add the GitHub Actions SP to the can-use-pat group (required for OBO tokens)"
}

variable "create_obo_token" {
  type        = bool
  description = "Whether to create an OBO token for the GitHub Actions SP"
}

variable "obo_token_comment" {
  type        = string
  description = "Comment for the OBO token"
}

variable "obo_token_lifetime_seconds" {
  type        = number
  description = "Lifetime of the OBO token in seconds. 0 means no expiration."
}

# ==============================================================================
# UNITY CATALOG
# ==============================================================================

variable "metastore_id" {
  type        = string
  description = "ID of the Unity Catalog metastore"
}

# ==============================================================================
# TAGS
# ==============================================================================

variable "common_tags" {
  type        = map(string)
  description = "Common tags to apply to all resources"
}
