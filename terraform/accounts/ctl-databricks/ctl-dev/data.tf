# Data source for Databricks configuration from AWS Secrets Manager

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.region}"
  # For ctl-dev: databricks/workspace-tf-tokens/ctl-dev-us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

data "databricks_group" "data_eng" {
  display_name = "databricks-ctl-dev-us-east-1-data-eng"
}

# Get the run_as service principal used in databricks.yml
data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-dev-us-east-1-hermes"
}

# GitHub Actions deploy SP — used for servicePrincipal.user grants so
# CI/CD can bind run_as service principals during DAB deployments.
data "databricks_service_principal" "github_actions" {
  display_name = "ctl-dev-us-east-1-github-actions"
}

# v4c principals that require access to shared metastore-level connections.
data "databricks_service_principal" "v4c_github_actions" {
  display_name = "ctl-external-contractors-us-east-1-github-actions"
}

data "databricks_service_principal" "v4c_hermes_run_as" {
  display_name = "ctl-external-contractors-us-east-1-hermes-development"
}

data "databricks_service_principal" "v4c_salesforce_run_as" {
  display_name = "ctl-external-contractors-us-east-1-salesforce"
}

# Get the external contractors service principal for cross-workspace permissions
# Service principals are workspace-scoped, so we fetch the application_id from
# ctl-external-contractors Terraform state and use it for permission grants
data "terraform_remote_state" "ctl_external_contractors" {
  backend = "s3"
  config = {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "accounts/ctl-databricks/ctl-external-contractors/terraform.tfstate"
    region = "us-east-1"
  }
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
