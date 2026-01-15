terraform {
  required_version = ">= 1.0"

  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.0"
    }
  }

  backend "s3" {
    bucket  = "hermes-shared-infra-terraform-state"
    key     = "datadog/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

# Datadog provider - credentials via TF_VAR_ environment variables
# Set in Spacelift context "datadog-credentials":
#   TF_VAR_datadog_api_key
#   TF_VAR_datadog_app_key
provider "datadog" {
  api_key = var.datadog_api_key
  app_key = var.datadog_app_key
  api_url = "https://api.datadoghq.com/"
}

# ==============================================================================
# DATABRICKS LOG INDEX
# ==============================================================================
# Routes all logs with source:databricks to a dedicated index.
# This allows separate retention policies and access control.
#
# After applying, logs matching source:databricks will be routed to this index
# instead of the default index.

resource "datadog_logs_index" "databricks" {
  name = "databricks-logs"

  filter {
    query = "source:databricks"
  }

  # Retention in days (adjust based on your Datadog plan)
  retention_days = var.databricks_logs_retention_days

  # Daily quota - set to 0 for unlimited (within plan limits)
  daily_limit = var.databricks_logs_daily_limit

  # Disable daily limit reset notification
  disable_daily_limit = var.databricks_logs_daily_limit == 0
}

# ==============================================================================
# RBAC: DATABRICKS LOGS READ-ONLY ROLE
# ==============================================================================
# Custom role for users who need read access to Databricks logs only.
# This role has the logs_read_data permission which allows viewing logs.
#
# IMPORTANT: After applying, you must manually configure the restriction query
# in Datadog UI to scope this role to only the databricks-logs index:
#
# 1. Go to: Organization Settings -> Data Access -> Restriction Queries
# 2. Create a restriction query: source:databricks
# 3. Attach the restriction query to the "Databricks Logs Reader" role
#
# This manual step is required because Terraform does not support managing
# Logs Restriction Queries (see: github.com/DataDog/terraform-provider-datadog/issues/1680)

data "datadog_permissions" "all" {}

resource "datadog_role" "databricks_logs_reader" {
  name = "Databricks Logs Reader"

  # logs_read_data - allows reading log data (scoped by restriction query)
  permission {
    id = data.datadog_permissions.all.permissions.logs_read_data
  }

  # logs_read_index_data - allows reading indexed log data
  permission {
    id = data.datadog_permissions.all.permissions.logs_read_index_data
  }
}
