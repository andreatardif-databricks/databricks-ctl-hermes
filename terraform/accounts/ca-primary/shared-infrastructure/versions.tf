# ==============================================================================
# TERRAFORM VERSION REQUIREMENTS
# ==============================================================================
# Specifies the required Terraform/OpenTofu version and provider versions

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  required_version = ">= 1.0"
}
