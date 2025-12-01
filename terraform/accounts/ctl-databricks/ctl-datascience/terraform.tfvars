# terraform/accounts/ctl-databricks/ctl-datascience/terraform.tfvars

# Databricks instance profile ARN for write access to backup bucket
# Note: S3 bucket policy requires the IAM role ARN, not the instance profile ARN
databricks_instance_profile_arn = "arn:aws:iam::135624721198:role/shared/ctl-datascience-us-east-1-base"

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "ctl-datascience"
}
