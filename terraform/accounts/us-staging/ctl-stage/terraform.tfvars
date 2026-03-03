# terraform/accounts/us-staging/ctl-stage/terraform.tfvars
# Variable values for ctl-stage Databricks workspace

# AWS Configuration
aws_region            = "us-east-1"
us_staging_account_id = "092841053073"

# Databricks Configuration
databricks_account_id                 = "2d75495c-f726-4a26-92a0-4d969b1874be"
workspace_name                        = "ctl-stage-us-east-1"
databricks_account_credentials_secret = "DATABRICKS_TERRAFORM_CONFIGURATION" # Existing secret from wakanda-data-pipeline

# Unity Catalog metastore (same as ctl-dev and ctl-external-contractors)
metastore_id = "898aaadd-cf61-4abd-94f5-d7174d6851d0"

# S3 Configuration
# Bucket name will be: ctl-stage-us-east-1-{random_6chars}
# Following the pattern from terraform-root-modules
workspace_root_bucket_prefix = "ctl-stage-us-east-1"

# Tags
common_tags = {
  aws_region     = "us-east-1"
  project_name   = "hermes"
  environment    = "us-staging"
  workspace_name = "ctl-stage"
  ManagedBy      = "terraform"
}
