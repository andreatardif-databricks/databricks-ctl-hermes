# terraform/accounts/us-staging/ctl-stage/variables.tf
# Input variables for ctl-stage Databricks workspace

# ==============================================================================
# AWS CONFIGURATION
# ==============================================================================

variable "aws_region" {
  type        = string
  description = "AWS region for resources"
  default     = "us-east-1"
}

variable "us_staging_account_id" {
  type        = string
  description = "AWS account ID for us-staging"
  default     = "092841053073"
}

variable "ctl_databricks_account_id" {
  type        = string
  description = "AWS account ID for ctl-databricks (where secrets are stored)"
  default     = "135624721198"
}

variable "ctl_databricks_secrets_role_arn" {
  type        = string
  description = "IAM role ARN in ctl-databricks account for reading secrets"
  # Using the Spacelift deploy role which has secretsmanager:* permissions
  default = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy"
}

# ==============================================================================
# DATABRICKS CONFIGURATION
# ==============================================================================

variable "databricks_account_id" {
  type        = string
  description = "Databricks account ID (UUID format)"
  # Get from: databricks account list --profile accounts
  default = "2d75495c-f726-4a26-92a0-4d969b1874be"
}

variable "workspace_name" {
  type        = string
  description = "Name of the Databricks workspace"
  default     = "ctl-stage-us-east-1"
}

variable "databricks_account_credentials_secret" {
  type        = string
  description = "Name of the Secrets Manager secret containing Databricks account credentials"
  # This secret already exists in ctl-databricks, created for wakanda-data-pipeline
  # Contains: databricks_client_id, databricks_client_secret, databricks_account_id
  default = "DATABRICKS_TERRAFORM_CONFIGURATION"
}

variable "metastore_id" {
  type        = string
  description = "ID of the Unity Catalog metastore to assign to the workspace"
  # This is the existing metastore in ctl-databricks account
}

# ==============================================================================
# NETWORKING
# ==============================================================================

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC (used for security group rules)"
  default     = "10.180.0.0/16"
}

# ==============================================================================
# S3 CONFIGURATION
# ==============================================================================

variable "workspace_root_bucket_prefix" {
  type        = string
  description = "Prefix for the S3 bucket name for Databricks workspace root storage. A random suffix will be appended."
  # Pattern follows terraform-root-modules: {customer}-{env}-{region}-{random}
  # e.g., ctl-stage-us-east-1-abc123
  default = "ctl-stage-us-east-1"
}

# ==============================================================================
# TAGS
# ==============================================================================

variable "common_tags" {
  type        = map(string)
  description = "Common tags to apply to all resources"
  default = {
    Project     = "hermes"
    Environment = "staging"
    ManagedBy   = "terraform"
    Workspace   = "ctl-stage-us-east-1"
  }
}
