# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS CATALOG CONFIGURATION
# ==============================================================================
# Manages schema permissions using role-based permission matrix
#
# IMPORTANT NOTES:
# 1. This grants access to existing V4C catalogs (managed by Wakanda)
# 2. State is stored in: hermes-ctl-databricks-terraform-state bucket
# 3. V4C catalogs are managed separately with their own state
# 4. Uses new role-based permission pattern for improved scalability

# ==============================================================================
# PRINCIPAL DEFINITIONS
# ==============================================================================
# Centralized mapping of principal keys to their resolved IDs

locals {
  databricks_principals = {
    "group:v4c"         = data.databricks_group.v4c.display_name
    "sp:github-actions" = data.databricks_service_principal.github_actions.application_id
    "sp:hermes-dev"     = local.run_as_service_principal_application_ids["hermes"]
    "sp:salesforce"     = local.run_as_service_principal_application_ids["salesforce"]
    "sp:alchemer"       = local.run_as_service_principal_application_ids["alchemer"]
  }

  # Define permission matrix for schemas (schema -> principal -> role)
  external_contractors_schema_permissions = {
    "ctl_external_contractors_v4c_silver.chimeradb" = {
      "sp:github-actions" = "use_schema_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
      "group:v4c"         = "admin"
    }
    "ctl_external_contractors_v4c_silver.salesforcedb" = {
      "sp:github-actions" = "use_schema_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
      "group:v4c"         = "admin"
    }
    "ctl_external_contractors_v4c_silver.alchemerdb" = {
      "sp:github-actions" = "use_schema_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
      "group:v4c"         = "admin"
    }
    "ctl_external_contractors_v4c_silver.commons" = {
      "sp:github-actions" = "use_schema_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
      "group:v4c"         = "admin"
    }
    "ctl_external_contractors_v4c_bronze.salesforcedb" = {
      "sp:hermes-dev" = "admin"
      "sp:salesforce" = "admin"
      "sp:alchemer"   = "admin"
      "group:v4c"     = "admin"
    }
    "ctl_external_contractors_v4c_bronze.alchemerdb" = {
      "sp:hermes-dev" = "admin"
      "sp:salesforce" = "admin"
      "sp:alchemer"   = "admin"
      "group:v4c"     = "admin"
    }
    "ctl_external_contractors_v4c_silver.platformdb" = {
      "sp:github-actions" = "use_schema_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
      "group:v4c"         = "admin"
    }
    "ctl_external_contractors_v4c_bronze.platformdb" = {
      "sp:github-actions" = "use_schema_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
      "group:v4c"         = "admin"
    }
    # NOTE: Permissions for ctl_dev_transformation.alchemerdb_privateai are granted
    # from ctl-dev workspace (where catalog is owned) using account-level group name.
  }
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create schemas in existing V4C catalogs

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  schemas = {
    "silver.salesforce" = {
      catalog_name = "ctl_external_contractors_v4c_silver"
      schema_name  = "salesforcedb"
      comment      = "Salesforce data source schema for external contractors - silver layer"
    }
    "silver.alchemer" = {
      catalog_name = "ctl_external_contractors_v4c_silver"
      schema_name  = "alchemerdb"
      comment      = "Alchemer data source schema for external contractors - silver layer"
    }
    "bronze.salesforce" = {
      catalog_name = "ctl_external_contractors_v4c_bronze"
      schema_name  = "salesforcedb"
      comment      = "Salesforce data source schema for external contractors - bronze layer"
    }
    "bronze.alchemer" = {
      catalog_name = "ctl_external_contractors_v4c_bronze"
      schema_name  = "alchemerdb"
      comment      = "Alchemer data source schema for external contractors - bronze layer"
    }
    "silver.commons" = {
      catalog_name = "ctl_external_contractors_v4c_silver"
      schema_name  = "commons"
      comment      = "Shared schema for platform libraries and utilities"
    }
    "silver.platform" = {
      catalog_name = "ctl_external_contractors_v4c_silver"
      schema_name  = "platformdb"
      comment      = "Platform data source schema for external contractors - silver layer"
    }
    "bronze.platform" = {
      catalog_name = "ctl_external_contractors_v4c_bronze"
      schema_name  = "platformdb"
      comment      = "Platform data source schema for external contractors - bronze layer"
    }
  }

  # Grant schema-level permissions
  principals         = local.databricks_principals
  schema_permissions = local.external_contractors_schema_permissions

  depends_on = [
    data.databricks_group.v4c,
    data.databricks_service_principal.run_as_sp
  ]
}

# ==============================================================================
# CATALOG PERMISSIONS
# ==============================================================================
# Grant catalog-level access on Wakanda-managed v4c bronze/silver catalogs.
# Databricks requires USE CATALOG on a catalog before any schema or table
# operations are possible, regardless of schema-level grants.

module "catalog_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # No catalogs to create here — v4c catalogs are owned by Wakanda.
  catalogs = {}

  principals = local.databricks_principals

  # Grant catalog-level permissions on the Wakanda-managed v4c catalogs.
  # All four run-as SPs and the v4c group need admin so they can operate on
  # the schemas and tables hermes manages within these catalogs.
  external_catalog_permissions = {
    "ctl_external_contractors_v4c_bronze" = {
      "group:v4c"         = "admin"
      "sp:github-actions" = "use_catalog_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
    }
    "ctl_external_contractors_v4c_silver" = {
      "group:v4c"         = "admin"
      "sp:github-actions" = "use_catalog_only"
      "sp:hermes-dev"     = "admin"
      "sp:salesforce"     = "admin"
      "sp:alchemer"       = "admin"
    }
  }

  depends_on = [
    module.github_actions_service_principal,
    module.run_as_service_principals,
  ]
}

# ==============================================================================
# VOLUME PERMISSIONS
# ==============================================================================
# Grant wheel upload access on existing Wakanda-managed volumes.

module "volume_permissions" {
  source = "../../../modules/databricks/volume"

  # No volumes are created here; only grant permissions on existing volumes.
  volumes = {}

  principals = local.databricks_principals

  volume_permissions = {
    "ctl_external_contractors_v4c_silver.chimeradb.external_libraries" = {
      "sp:github-actions" = "read_write"
    }
    "ctl_external_contractors_v4c_silver.alchemerdb.external_libraries" = {
      "sp:github-actions" = "read_write"
    }
    "ctl_external_contractors_v4c_silver.salesforcedb.external_libraries" = {
      "sp:github-actions" = "read_write"
    }
  }

  depends_on = [
    module.schemas,
    module.catalog_permissions,
  ]
}

# ==============================================================================
# COMMONS VOLUME
# ==============================================================================
# Creates the centralized external_libraries volume in the commons schema.
# Kept separate from module "volume_permissions" above to avoid a PUT-replace
# conflict on the Wakanda-managed per-schema volumes.

module "commons_volumes" {
  source = "../../../modules/databricks/volume"

  volumes = {
    "commons_external_libraries" = {
      catalog_name = "ctl_external_contractors_v4c_silver"
      schema_name  = "commons"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Centralized storage for Python wheels shared across all pipeline schemas"
    }
  }

  principals = local.databricks_principals

  volume_permissions = {
    "ctl_external_contractors_v4c_silver.commons.external_libraries" = {
      "sp:github-actions" = "read_write"
      "sp:hermes-dev"     = "read_only"
      "sp:salesforce"     = "read_only"
      "sp:alchemer"       = "read_only"
      "group:v4c"         = "admin"
    }
  }

  depends_on = [module.schemas]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading redpanda-ingest-raw bucket from data-sandbox
# (Managed in ctl-dev workspace, referenced here for shared access)

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - EXTERNAL LOCATION
# ==============================================================================
# External location for redpanda-ingest-raw bucket
# (Managed in ctl-dev workspace, including ALL grants to avoid state conflicts)
#
# IMPORTANT: Do NOT add a separate databricks_grants resource here!
# The databricks_grants resource uses PUT API (replaces all grants), not PATCH.
# Multiple Terraform states managing the same resource will overwrite each other.
# All grants for this external location are managed in ctl-dev/unity_catalog.tf
# where the external location is created.

# ==============================================================================
# SERVICE CREDENTIAL: AWS Secrets Manager Access
# ==============================================================================
# Registers the shared IAM role as a Unity Catalog Service Credential.
# Developers use: dbutils.credentials.getServiceCredentialsProvider('hermes-ctl-external-contractors-aws-secrets-manager')

module "secrets_service_credential" {
  source = "../../../modules/databricks/service-credential"

  name    = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-aws-secrets-manager"
  comment = "Service credential for accessing AWS Secrets Manager in ctl-databricks account (135624721198)"

  # Reference the IAM role from shared infrastructure
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_secrets_role_arn

  # Set ownership to v4c group
  owner = data.databricks_group.v4c.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Grant permissions
  grants_list = [
    {
      principal  = data.databricks_group.v4c.display_name
      privileges = ["ACCESS"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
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
