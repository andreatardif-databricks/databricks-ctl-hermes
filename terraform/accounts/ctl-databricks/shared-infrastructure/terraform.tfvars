# terraform/accounts/ctl-databricks/shared-infrastructure/terraform.tfvars

# Two-run requirement for IAM role self-assuming
# Set to true for FIRST apply (creates role without self-reference)
# Set to false for SECOND apply (adds self-assuming trust policy)
# See README.md in terraform/spacelift/ctl-databricks/shared-infrastructure/ for details
first_run = false

# Databricks instance profile ARN for read access
# This should be the instance profile used by Databricks clusters
# You can get this from the Databricks workspace or use the ctl-dev workspace instance profile
databricks_instance_profile_arn = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"

# Databricks account ID for Unity Catalog External ID
# Get this from: databricks account list --profile accounts
databricks_account_id = "2d75495c-f726-4a26-92a0-4d969b1874be"

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "shared-infrastructure"
}
