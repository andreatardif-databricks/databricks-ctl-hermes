# Data source for Databricks configuration from AWS Secrets Manager

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.region}"
  # For ctl-external-contractors-: databricks/workspace-tf-tokens/ctl-external-contractors--us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

data "databricks_group" "v4c" {
  display_name = "databricks-ctl-external-contractors-us-east-1-v4c"
}

data "databricks_group" "data_eng" {
  display_name = "databricks-ctl-external-contractors-us-east-1-data-eng"
}

# Get the run_as service principal used in databricks.yml
data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-external-contractors-us-east-1-hermes-development"
}

# GitHub Actions deploy SP — used for catalog-level USE_CATALOG grants so
# CI/CD can upload external library wheels to Volumes.
data "databricks_service_principal" "github_actions" {
  display_name = "ctl-external-contractors-us-east-1-github-actions"
}

# Reference the shared IAM role created in shared-infrastructure
data "terraform_remote_state" "shared_infrastructure" {
  backend = "s3"
  config = {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "accounts/ctl-databricks/shared-infrastructure/terraform.tfstate"
    region = "us-east-1"
  }
}

# Reference shared storage credential from ctl-dev
data "databricks_storage_credential" "cross_account_redpanda" {
  name = "redpanda-data-sandbox-read"
}

# Reference shared external location from ctl-dev
data "databricks_external_location" "cross_account_redpanda" {
  name = "redpanda-ingest-raw"
}
