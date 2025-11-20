# terraform/accounts/ctl-databricks/research-impact-backup/terraform.tfvars

# Databricks instance profile ARN for write access to backup bucket
databricks_instance_profile_arn = "arn:aws:iam::135624721198:role/databricks-s3-access"


# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "research-impact-backup"
}
