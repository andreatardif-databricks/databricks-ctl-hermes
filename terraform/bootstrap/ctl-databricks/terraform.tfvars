# terraform/bootstrap/ctl-databricks/terraform.tfvars

# AWS Configuration
aws_profile = "ctl-databricks-sso-administrator-access"
aws_region  = "us-east-1"

# Project Configuration
project_name = "hermes"
environment  = "ctl-databricks"

# IAM Configuration
use_admin_policy = false # Use custom policy for better security

# Common Tags
common_tags = {
  Owner      = "data-eng-team"
  Purpose    = "spacelift-bootstrap"
  CostCenter = "engineering"
}
