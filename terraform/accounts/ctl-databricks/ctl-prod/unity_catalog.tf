# ==============================================================================
# CTL-PROD UNITY CATALOG CONFIGURATION
# ==============================================================================
# Cross-account S3 read access from prod account (471112657116) via UC
# Storage Credential + External Location, plus catalogs/schemas/volumes.

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  databricks_principals = {
    "sp:chimera"        = module.run_as_service_principals["chimera"].application_id
    "sp:salesforce"     = module.run_as_service_principals["salesforce"].application_id
    "sp:alchemer"       = module.run_as_service_principals["alchemer"].application_id
    "sp:github-actions" = module.github_actions_service_principal.application_id
    "group:data_eng"    = data.databricks_group.data_eng.display_name
  }

  prod_catalog_permissions = {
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
# Storage credential for reading hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw
# bucket from the prod account (471112657116).
# Uses the IAM role created in ctl-databricks/shared-infrastructure (databricks-uc-storage-credential-redpanda-prod).

module "redpanda_prod_storage_credential" {
  source = "../../../modules/databricks/storage-credential"

  name          = "redpanda-prod-ctl-prod-read"
  comment       = "Cross-account read access to hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw in prod (471112657116)"
  role_arn      = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_prod_role_arn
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

module "redpanda_prod_external_location" {
  source = "../../../modules/databricks/external-location"

  name            = "redpanda-ingest-raw-ctl-prod"
  url             = "s3://hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw/"
  credential_name = module.redpanda_prod_storage_credential.name
  comment         = "Redpanda prod data ingestion from prod account (471112657116)"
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

  depends_on = [module.redpanda_prod_storage_credential]
}

# ==============================================================================
# CATALOG CREATION AND PERMISSIONS
# ==============================================================================

module "catalog_creation_and_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id          = var.metastore_id
  workspace_id          = var.workspace_id
  workspace_name        = var.workspace
  workspace_name_prefix = "ctl_prod"

  catalogs = {
    "bronze" = { comment = "Bronze layer catalog for ctl-prod workspace" }
    "silver" = { comment = "Silver layer catalog for ctl-prod workspace" }
  }

  principals          = local.databricks_principals
  catalog_permissions = local.prod_catalog_permissions

  depends_on = [module.github_actions_service_principal, module.run_as_service_principals]
}

# ==============================================================================
# SCHEMA CREATION
# ==============================================================================

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  schemas = {
    "bronze.chimera" = {
      catalog_name = "ctl_prod_bronze"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema - bronze layer"
    }
    "silver.chimera" = {
      catalog_name = "ctl_prod_silver"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema - silver layer"
    }
    "silver.commons" = {
      catalog_name = "ctl_prod_silver"
      schema_name  = "commons"
      comment      = "Shared schema for platform libraries and utilities"
    }
  }

  principals = local.databricks_principals
  schema_permissions = {
    "ctl_prod_silver.chimeradb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_prod_bronze.chimeradb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_prod_silver.commons" = {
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

  volumes = {
    "external_libraries" = {
      catalog_name = "ctl_prod_silver"
      schema_name  = "chimeradb"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Storage for Python wheels and libraries deployed by alchemy CI/CD"
    }
    "commons_external_libraries" = {
      catalog_name = "ctl_prod_silver"
      schema_name  = "commons"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Centralized storage for Python wheels shared across all pipeline schemas"
    }
  }

  principals = local.databricks_principals
  volume_permissions = {
    "ctl_prod_silver.chimeradb.external_libraries" = {
      "sp:chimera"        = "read_write"
      "sp:github-actions" = "read_write"
      "group:data_eng"    = "admin"
    }
    "ctl_prod_silver.commons.external_libraries" = {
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
# Registers the shared IAM role as a Unity Catalog Service Credential.
# Developers use: dbutils.credentials.getServiceCredentialsProvider('hermes-ctl-prod-aws-secrets-manager')

module "secrets_service_credential" {
  source = "../../../modules/databricks/service-credential"

  name    = "hermes-ctl-prod-aws-secrets-manager"
  comment = "Service credential for accessing AWS Secrets Manager in ctl-databricks account (135624721198)"

  # Reference the IAM role from shared infrastructure
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_secrets_prod_role_arn

  # Set ownership to data engineering group
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Grant permissions
  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["ACCESS"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["chimera"]
      privileges = ["ACCESS"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["salesforce"]
      privileges = ["ACCESS"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["ACCESS"]
    }
  ]
}
