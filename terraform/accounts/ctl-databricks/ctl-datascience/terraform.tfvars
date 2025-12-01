# terraform/accounts/ctl-databricks/ctl-datascience/terraform.tfvars

# Databricks instance profile ARN for write access to backup bucket
databricks_instance_profile_arn = "arn:aws:iam::135624721198:instance-profile/shared/ctl-datascience-us-east-1-base"

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "ctl-datascience"
}
