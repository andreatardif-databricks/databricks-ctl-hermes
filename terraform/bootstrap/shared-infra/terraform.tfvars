# terraform/bootstrap/shared-infra/terraform.tfvars

# AWS Configuration
# aws_profile is intentionally not set here - CI uses OIDC credentials.
# For local development, use: TF_VAR_aws_profile=shared-infra
aws_region = "us-east-1"

# Project Configuration
project_name = "hermes"
environment  = "shared-infra"

# Common Tags
common_tags = {
  Owner      = "data-eng-team"
  Purpose    = "terraform-state"
  CostCenter = "engineering"
}
