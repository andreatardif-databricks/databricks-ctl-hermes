# terraform/accounts/ctl-databricks/shared-infrastructure/terraform.tfvars

# Databricks instance profile ARN for read access
# This should be the instance profile used by Databricks clusters
# You can get this from the Databricks workspace or use the ctl-dev workspace instance profile
databricks_instance_profile_arn = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"

# Databricks account ID for Unity Catalog External ID
# Get this from: databricks account list --profile accounts
databricks_account_id = "PLACEHOLDER_DATABRICKS_ACCOUNT_ID"

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "shared-infrastructure"
}
