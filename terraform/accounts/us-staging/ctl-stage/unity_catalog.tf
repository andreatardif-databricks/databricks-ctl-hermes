# ==============================================================================
# CTL-STAGE UNITY CATALOG CONFIGURATION
# ==============================================================================
# Cross-account S3 read access from preprod account (533267194638) via UC
# Storage Credential + External Location, plus catalogs/schemas/volumes.

# ==============================================================================
# DATA SOURCES
# ==============================================================================

data "databricks_group" "data_eng" {
  provider     = databricks.workspace
  display_name = "databricks-ctl-stage-us-east-1-data-eng"
}

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  databricks_principals = {
    "sp:chimera"        = module.run_as_service_principals["chimera"].application_id
    "sp:github-actions" = module.github_actions_service_principal.application_id
    "group:data_eng"    = data.databricks_group.data_eng.display_name
  }

  stage_catalog_permissions = {
    "bronze" = {
      "sp:chimera"        = "admin"
      "sp:github-actions" = "admin"
      "group:data_eng"    = "admin"
    }
    "silver" = {
      "sp:chimera"        = "admin"
      "sp:github-actions" = "admin"
      "group:data_eng"    = "admin"
    }
  }
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw
# bucket from the preprod account (533267194638).
# Uses the IAM role created in us-staging/shared-infrastructure (databricks-uc-storage-credential-redpanda-preprod-stage).

module "redpanda_stage_storage_credential" {
  source = "../../../modules/databricks/storage-credential"

  providers = {
    databricks = databricks.workspace
  }

  name          = "redpanda-preprod-ctl-stage-read"
  comment       = "Cross-account read access to hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw in preprod (533267194638)"
  role_arn      = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_preprod_stage_role_arn
  owner         = data.databricks_group.data_eng.display_name
  force_destroy = false

  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["CREATE_EXTERNAL_LOCATION"]
    },
    {
      principal  = module.run_as_service_principals["chimera"].application_id
      privileges = ["READ_FILES"]
    }
  ]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - EXTERNAL LOCATION
# ==============================================================================

module "redpanda_stage_external_location" {
  source = "../../../modules/databricks/external-location"

  providers = {
    databricks = databricks.workspace
  }

  name            = "redpanda-ingest-raw-ctl-stage"
  url             = "s3://hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw/"
  credential_name = module.redpanda_stage_storage_credential.name
  comment         = "Redpanda stage data ingestion from preprod account (533267194638)"
  owner           = data.databricks_group.data_eng.display_name
  force_destroy   = false
  skip_validation = true

  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = module.run_as_service_principals["chimera"].application_id
      privileges = ["READ_FILES", "BROWSE"]
    }
  ]

  depends_on = [module.redpanda_stage_storage_credential]
}

# ==============================================================================
# CATALOG CREATION AND PERMISSIONS
# ==============================================================================
# Creates ctl_stage_bronze and ctl_stage_silver catalogs.
# workspace_name_prefix = "ctl_stage" overrides the default (ctl_stage_us_east_1)
# to produce cleaner catalog names consistent with ctl-dev pattern.

module "catalog_creation_and_permissions" {
  source = "../../../modules/databricks/catalog"

  providers = {
    databricks = databricks.workspace
  }

  metastore_id          = var.metastore_id
  workspace_id          = databricks_mws_workspaces.this.workspace_id
  workspace_name        = var.workspace_name
  workspace_name_prefix = "ctl_stage"

  catalogs = {
    "bronze" = { comment = "Bronze layer catalog for ctl-stage workspace" }
    "silver" = { comment = "Silver layer catalog for ctl-stage workspace" }
  }

  principals          = local.databricks_principals
  catalog_permissions = local.stage_catalog_permissions

  depends_on = [module.github_actions_service_principal, module.run_as_service_principals]
}

# ==============================================================================
# SCHEMA CREATION
# ==============================================================================

module "schemas" {
  source = "../../../modules/databricks/schema"

  providers = {
    databricks = databricks.workspace
  }

  metastore_id = var.metastore_id

  schemas = {
    "silver.chimera" = {
      catalog_name = "ctl_stage_silver"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema - silver layer"
    }
    "bronze.chimera" = {
      catalog_name = "ctl_stage_bronze"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema - bronze layer"
    }
    "silver.commons" = {
      catalog_name = "ctl_stage_silver"
      schema_name  = "commons"
      comment      = "Shared schema for platform libraries and utilities"
    }
  }

  principals = local.databricks_principals
  schema_permissions = {
    "ctl_stage_silver.chimeradb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_stage_bronze.chimeradb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_stage_silver.commons" = {
      "sp:github-actions" = "use_schema_only"
    }
  }

  depends_on = [module.catalog_creation_and_permissions]
}

# ==============================================================================
# VOLUMES
# ==============================================================================

module "volumes" {
  source = "../../../modules/databricks/volume"

  providers = {
    databricks = databricks.workspace
  }

  volumes = {
    "external_libraries" = {
      catalog_name = "ctl_stage_silver"
      schema_name  = "chimeradb"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Storage for Python wheels and libraries deployed by alchemy CI/CD"
    }
    "commons_external_libraries" = {
      catalog_name = "ctl_stage_silver"
      schema_name  = "commons"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Centralized storage for Python wheels shared across all pipeline schemas"
    }
  }

  principals = local.databricks_principals
  volume_permissions = {
    "ctl_stage_silver.chimeradb.external_libraries" = {
      "sp:chimera"        = "read_write"
      "sp:github-actions" = "read_write"
      "group:data_eng"    = "admin"
    }
    "ctl_stage_silver.commons.external_libraries" = {
      "sp:chimera"        = "read_only"
      "sp:github-actions" = "read_write"
      "group:data_eng"    = "admin"
    }
  }

  depends_on = [module.schemas]
}

# ==============================================================================
# SERVICE CREDENTIAL: AWS Secrets Manager Access
# ==============================================================================
# Registers the shared IAM role (provisioned in us-staging/shared-infrastructure)
# as a Unity Catalog Service Credential for the ctl-stage workspace.
#
# Developers use:
#   dbutils.credentials.getServiceCredentialsProvider('ctl-stage-us-east-1-aws-secrets-manager')

module "secrets_service_credential" {
  source = "../../../modules/databricks/service-credential"

  providers = {
    databricks = databricks.workspace
  }

  name    = "${var.workspace_name}-aws-secrets-manager"
  comment = "Service credential for accessing AWS Secrets Manager in us-staging account (092841053073)"

  role_arn      = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_secrets_role_arn
  owner         = data.databricks_group.data_eng.display_name
  force_destroy = false

  # Use grants_list (not grants) because SP application IDs are apply-time values
  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["ACCESS"]
    },
    {
      principal  = module.run_as_service_principals["chimera"].application_id
      privileges = ["ACCESS"]
    },
    {
      principal  = module.run_as_service_principals["salesforce"].application_id
      privileges = ["ACCESS"]
    },
    {
      principal  = module.run_as_service_principals["alchemer"].application_id
      privileges = ["ACCESS"]
    }
  ]
}
