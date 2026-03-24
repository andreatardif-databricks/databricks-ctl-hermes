variable "project" {
  description = "Project name"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Project   = "hermes"
    ManagedBy = "terraform"
  }
}

variable "service_display_name" {
  type        = string
  description = "Display name for the Databricks service principal"
}

variable "workspace_name" {
  type        = string
  description = "Databricks workspace name"
}

variable "region" {
  type        = string
  description = "AWS region"
}

variable "add_to_pat_group" {
  type        = bool
  description = "Whether to add service principal to PAT group"
}

variable "create_obo_token" {
  type        = bool
  description = "Whether to create OBO token"
}

variable "obo_token_comment" {
  type        = string
  description = "Comment for the OBO token"
}

# Catalog-related variables
variable "workspace_id" {
  description = "Databricks workspace ID"
  type        = string
}

variable "metastore_id" {
  description = "Databricks metastore ID"
  type        = string
}

variable "external_contractors_workspace_id" {
  description = "Databricks workspace ID for ctl-external-contractors (for catalog binding)"
  type        = string
}

# ==============================================================================
# REDPANDA S3 VARIABLES
# ==============================================================================

variable "redpanda_s3_environment" {
  description = "Environment name of the AWS account where the Redpanda S3 bucket lives (e.g. preprod)"
  type        = string
}

# ==============================================================================
# LAKEFLOW CONNECT VARIABLES
# ==============================================================================

variable "chimera_dev_secret_arn" {
  description = "ARN of the AWS Secrets Manager secret containing chimera-dev database credentials (in preprod account)"
  type        = string
}

# ==============================================================================
# CHIMERA KMS FIELD ENCRYPTION
# ==============================================================================

variable "enable_chimera_kms_credential" {
  description = "Enable the Chimera KMS service credential. Set to true AFTER shared-infrastructure has been applied and the IAM role output exists in remote state."
  type        = bool
  default     = false
}

# ==============================================================================
# DATADOG VARIABLES
# ==============================================================================

variable "datadog_api_key_secret_arn" {
  description = "ARN of the Datadog API key secret in Secrets Manager (ctl-databricks account)"
  type        = string
}
