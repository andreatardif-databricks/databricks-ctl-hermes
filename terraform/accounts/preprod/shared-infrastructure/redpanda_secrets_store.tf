# ==============================================================================
# REDPANDA SECRETS STORE
# ==============================================================================
# Creates secrets in Redpanda's Secrets Store for pipeline consumption
# These secrets are referenced by pipelines at runtime
#
# This Terraform configuration automatically creates:
# 1. AWS_ACCESS_KEY_ID - For S3 write access
# 2. AWS_SECRET_ACCESS_KEY - For S3 write access
#
# Note: PostgreSQL DSN is NOT stored as a secret because:
# - It's already in terraform.tfvars
# - Uses IAM authentication (no password)
# - Can be injected directly into pipeline template
#
# All secrets use Cluster scope (available to all pipelines in the cluster)
# Pipeline template references these via ${SECRET_NAME} syntax
#
# No manual steps required - Terraform manages the complete lifecycle!

# ------------------------------------------------------------------------------
# AWS Credentials for S3 Access
# ------------------------------------------------------------------------------
resource "redpanda_secret" "aws_access_key_id" {
  name = "AWS_ACCESS_KEY_ID"

  # Create as placeholder, will be populated after IAM user creation
  secret_data = module.redpanda_s3_pipeline_user.access_key_id

  # Scope determines where secret can be used
  # "cluster" = available to all pipelines in the cluster
  scope = {
    cluster_id = module.redpanda_cluster.id
  }

  labels = {
    managed_by  = "terraform"
    environment = var.environment
    purpose     = "s3-access"
  }

  depends_on = [
    module.redpanda_cluster,
    module.redpanda_s3_pipeline_user
  ]
}

resource "redpanda_secret" "aws_secret_access_key" {
  name = "AWS_SECRET_ACCESS_KEY"

  # Create as placeholder, will be populated after IAM user creation
  secret_data = module.redpanda_s3_pipeline_user.secret_access_key

  # Scope determines where secret can be used
  scope = {
    cluster_id = module.redpanda_cluster.id
  }

  labels = {
    managed_by  = "terraform"
    environment = var.environment
    purpose     = "s3-access"
  }

  depends_on = [
    module.redpanda_cluster,
    module.redpanda_s3_pipeline_user
  ]
}
