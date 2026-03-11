variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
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
# TAGS
# ==============================================================================

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    ManagedBy   = "terraform"
    Environment = "prod"
  }
}
