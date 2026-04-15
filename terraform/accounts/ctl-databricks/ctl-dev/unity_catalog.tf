# ==============================================================================
# CTL-DEV CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog and schema permissions using role-based permission matrix
# 
# IMPORTANT NOTES:
# 1. This grants access to existing Wakanda catalogs
# 2. State is stored in: hermes-ctl-databricks-terraform-state bucket
# 3. Wakanda catalogs are managed separately with their own state
# 4. Uses new role-based permission pattern for improved scalability

# ==============================================================================
# PRINCIPAL DEFINITIONS
# ==============================================================================
# Centralized mapping of principal keys to their resolved IDs

locals {
  databricks_principals = {
    # Stable app ID for account-level github-actions SP; display_name lookup is not workspace-consistent.
    "sp:github-actions"              = "b65862f3-146a-4247-80ba-ba2d4f14d5ee"
    "sp:github-actions-hermes"       = local.run_as_service_principal_application_ids["hermes"]
    "sp:salesforce"                  = local.run_as_service_principal_application_ids["salesforce"]
    "sp:alchemer"                    = local.run_as_service_principal_application_ids["alchemer"]
    "group:data_eng"                 = data.databricks_group.data_eng.display_name
    "group:external-contractors-v4c" = "databricks-ctl-external-contractors-us-east-1-v4c"
  }

  # Define permission matrix for catalogs (catalog -> principal -> role)
  dev_catalog_permissions = {
    "bronze" = {
      "sp:github-actions"        = "use_catalog_only"
      "sp:github-actions-hermes" = "admin"
      "sp:salesforce"            = "admin"
      "sp:alchemer"              = "admin"
      "group:data_eng"           = "admin"
    }
    "silver" = {
      "sp:github-actions"        = "use_catalog_only"
      "sp:github-actions-hermes" = "admin"
      "sp:salesforce"            = "admin"
      "sp:alchemer"              = "admin"
      "group:data_eng"           = "admin"
    }
  }

  # Catalog-level permissions for external contractors on transformation catalog
  # The transformation catalog is managed by Wakanda but grants are managed here
  external_contractors_catalog_permissions = {
    "ctl_dev_transformation" = {
      "group:external-contractors-v4c" = "use_catalog_only"
    }
  }

  # Schema-level permissions for cross-workspace access
  # Grants on ctl_dev_transformation catalog (managed by Wakanda) for external contractors
  # Using group name string directly (account-level group) following Wakanda pattern
  external_contractors_transformation_grants = {
    "ctl_dev_transformation.alchemerdb_privateai" = {
      "group:external-contractors-v4c" = "read_only"
    }
  }
}

# ==============================================================================
# CATALOG CREATION AND PERMISSIONS
# ==============================================================================
# Create catalogs and grant access using role-based permissions

module "catalog_creation_and_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Create catalogs for ctl-dev workspace
  catalogs = {
    "bronze" = {
      comment = "Bronze layer catalog for ctl-dev workspace"
    }
    "silver" = {
      comment = "Silver layer catalog for ctl-dev workspace"
    }
  }

  # Role-based permission configuration for created catalogs
  principals          = local.databricks_principals
  catalog_permissions = local.dev_catalog_permissions

  # Grant permissions on external catalogs (not created by this module)
  external_catalog_permissions = local.external_contractors_catalog_permissions

  depends_on = [
    module.github_actions_service_principal,
    module.bind_transformation_to_external_contractors
  ]
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create schemas in existing catalogs

# Import existing schemas that were created outside of Terraform
import {
  to = module.schemas.databricks_schema.main["silver.chimera"]
  id = "ctl_dev_silver.chimeradb"
}

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Create chimera schema in silver catalog
  schemas = {
    "silver.chimera" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema - silver layer"
    }
    "silver.salesforce" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "salesforcedb"
      comment      = "Salesforce data source schema - silver layer"
    }
    "silver.alchemer" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "alchemerdb"
      comment      = "Alchemer data source schema - silver layer"
    }
    "bronze.salesforce" = {
      catalog_name = "ctl_dev_bronze"
      schema_name  = "salesforcedb"
      comment      = "Salesforce data source schema - bronze layer"
    }
    "bronze.alchemer" = {
      catalog_name = "ctl_dev_bronze"
      schema_name  = "alchemerdb"
      comment      = "Alchemer data source schema - bronze layer"
    }
    "bronze.platform" = {
      catalog_name = "ctl_dev_bronze"
      schema_name  = "platformdb"
      comment      = "Platform data source schema - bronze layer"
    }
    "silver.commons" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "commons"
      comment      = "Shared schema for platform libraries and utilities"
    }
    "silver.platform" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "platformdb"
      comment      = "Platform data source schema - silver layer"
    }
  }

  principals = local.databricks_principals
  schema_permissions = {
    "ctl_dev_silver.chimeradb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_dev_silver.alchemerdb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_dev_silver.salesforcedb" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_dev_silver.commons" = {
      "sp:github-actions" = "use_schema_only"
    }
    "ctl_dev_silver.platformdb" = {
      "sp:github-actions"        = "use_schema_only"
      "sp:github-actions-hermes" = "admin"
      "sp:salesforce"            = "admin"
      "sp:alchemer"              = "admin"
      "group:data_eng"           = "admin"
    }
    "ctl_dev_bronze.platformdb" = {
      "sp:github-actions"        = "use_schema_only"
      "sp:github-actions-hermes" = "admin"
      "sp:salesforce"            = "admin"
      "sp:alchemer"              = "admin"
      "group:data_eng"           = "admin"
    }
  }

  depends_on = [
    module.github_actions_service_principal,
    module.catalog_creation_and_permissions
  ]
}

# ==============================================================================
# VOLUMES: Managed volumes for workspace operations
# ==============================================================================

module "volumes" {
  source = "../../../modules/databricks/volume"

  # Define volumes to create
  volumes = {
    "commons_external_libraries" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "commons"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Centralized storage for Python wheels shared across all pipeline schemas"
    }
  }

  # Principal mapping for permission grants
  principals = local.databricks_principals

  # Volume-level permission assignments
  volume_permissions = {
    "ctl_dev_silver.commons.external_libraries" = {
      "sp:github-actions"        = "read_write"
      "sp:github-actions-hermes" = "read_write"
      "sp:salesforce"            = "read_only"
      "sp:alchemer"              = "read_only"
      "group:data_eng"           = "admin"
    }
  }

  depends_on = [module.schemas]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading redpanda-ingest-raw bucket from data-sandbox

module "redpanda_storage_credential" {
  source = "../../../modules/databricks/storage-credential"

  name    = "redpanda-data-sandbox-read"
  comment = "Cross-account read access to redpanda-ingest-raw bucket in data-sandbox (851725615284)"

  # Reference the IAM role from shared infrastructure
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_role_arn

  # Set ownership to data engineering group
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Grant permissions
  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["CREATE_EXTERNAL_LOCATION"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["salesforce"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = data.terraform_remote_state.ctl_external_contractors.outputs.application_id
      privileges = ["READ_FILES"]
    }
  ]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - EXTERNAL LOCATION
# ==============================================================================
# External location for redpanda-ingest-raw bucket

module "redpanda_external_location" {
  source = "../../../modules/databricks/external-location"

  name            = "redpanda-ingest-raw"
  url             = "s3://redpanda-ingest-raw/"
  credential_name = module.redpanda_storage_credential.name
  comment         = "Redpanda data ingestion from data-sandbox account - serverless accessible"

  # Set ownership to data engineering group
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Skip validation since this is read-only access (role lacks s3:PutObject permission)
  skip_validation = true

  # Grant permissions to all workspace principals that need access
  # IMPORTANT: All grants for this external location MUST be managed here to avoid
  # Terraform state conflicts. The databricks_grants resource uses PUT API (replaces
  # all grants), not PATCH. Multiple Terraform states managing the same resource
  # will overwrite each other's grants on every apply.
  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["salesforce"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = data.terraform_remote_state.ctl_external_contractors.outputs.application_id
      privileges = ["READ_FILES", "BROWSE"]
    }
  ]

  depends_on = [module.redpanda_storage_credential]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - PREPROD REDPANDA STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw
# bucket from the preprod account (533267194638)

module "redpanda_preprod_storage_credential" {
  source = "../../../modules/databricks/storage-credential"

  name    = "redpanda-preprod-ctl-dev-read"
  comment = "Cross-account read access to hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw bucket in preprod (533267194638)"

  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_preprod_role_arn

  owner = data.databricks_group.data_eng.display_name

  force_destroy = false

  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["CREATE_EXTERNAL_LOCATION"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["salesforce"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = data.terraform_remote_state.ctl_external_contractors.outputs.application_id
      privileges = ["READ_FILES"]
    }
  ]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - PREPROD REDPANDA EXTERNAL LOCATION
# ==============================================================================

module "redpanda_preprod_external_location" {
  source = "../../../modules/databricks/external-location"

  name            = "redpanda-ingest-raw-preprod"
  url             = "s3://hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw/"
  credential_name = module.redpanda_preprod_storage_credential.name
  comment         = "Redpanda dev data ingestion from preprod account (533267194638)"

  owner = data.databricks_group.data_eng.display_name

  force_destroy = false

  # Skip validation since role has read-only access (no s3:PutObject)
  skip_validation = true

  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["salesforce"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = data.terraform_remote_state.ctl_external_contractors.outputs.application_id
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = "databricks-ctl-external-contractors-us-east-1-v4c"
      privileges = ["READ_FILES", "BROWSE"]
    }
  ]

  depends_on = [module.redpanda_preprod_storage_credential]
}

# ==============================================================================
# S3 ACCESS - PLATFORMDB STAGE STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading us-stage-platformdb-ingest-raw bucket.
# Bucket is in the same ctl-databricks account (135624721198) — no cross-account bucket policy needed.

module "platformdb_stage_storage_credential" {
  source = "../../../modules/databricks/storage-credential"

  name    = "platformdb-stage-ctl-dev-read"
  comment = "Read access to us-stage-platformdb-ingest-raw in ctl-databricks account (135624721198) for history backfill"

  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_platformdb_stage_role_arn

  owner = data.databricks_group.data_eng.display_name

  force_destroy = false

  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["CREATE_EXTERNAL_LOCATION"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["READ_FILES"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["READ_FILES"]
    }
  ]
}

# ==============================================================================
# S3 ACCESS - PLATFORMDB STAGE EXTERNAL LOCATION
# ==============================================================================

module "platformdb_stage_external_location" {
  source = "../../../modules/databricks/external-location"

  name            = "platformdb-ingest-raw-stage"
  url             = "s3://us-stage-platformdb-ingest-raw/"
  credential_name = module.platformdb_stage_storage_credential.name
  comment         = "PlatformDB stage data ingestion bucket in ctl-databricks account (135624721198) — used for DLT history backfill"

  owner = data.databricks_group.data_eng.display_name

  force_destroy = false

  # Skip validation since role has read-only access (no s3:PutObject)
  skip_validation = true

  grants_list = [
    {
      principal  = data.databricks_group.data_eng.display_name
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["READ_FILES", "BROWSE"]
    },
    {
      principal  = local.run_as_service_principal_application_ids["alchemer"]
      privileges = ["READ_FILES", "BROWSE"]
    }
  ]

  depends_on = [module.platformdb_stage_storage_credential]
}

# ==============================================================================
# SERVICE CREDENTIAL: AWS Secrets Manager Access
# ==============================================================================
# Registers the shared IAM role as a Unity Catalog Service Credential.
# Developers use: dbutils.credentials.getServiceCredentialsProvider('hermes-ctl-dev-aws-secrets-manager')

module "secrets_service_credential" {
  source = "../../../modules/databricks/service-credential"

  name    = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-aws-secrets-manager"
  comment = "Service credential for accessing AWS Secrets Manager in ctl-databricks account (135624721198)"

  # Reference the IAM role from shared infrastructure
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_secrets_role_arn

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

# ==============================================================================
# SERVICE CREDENTIAL: Chimera KMS Field-Encryption Decrypt
# ==============================================================================
# Registers the shared IAM role as a Unity Catalog Service Credential.
# DLT pipelines use this credential to decrypt Chimera field-level encrypted data.
#
# Gated on enable_chimera_kms_credential — set to true AFTER shared-infrastructure
# has been applied and the IAM role output exists in remote state.

module "chimera_kms_service_credential" {
  count  = var.enable_chimera_kms_credential ? 1 : 0
  source = "../../../modules/databricks/service-credential"

  name    = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-chimera-kms-access"
  comment = "Service credential for decrypting Chimera field-level encrypted data via KMS"

  # Reference the IAM role from shared infrastructure
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_chimera_kms_role_arn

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
      principal  = local.run_as_service_principal_application_ids["hermes"]
      privileges = ["ACCESS"]
    },
  ]
}

# ==============================================================================
# CROSS-WORKSPACE CATALOG BINDING
# ==============================================================================
# Bind ctl_dev_transformation catalog to ctl-external-contractors workspace
# The transformation catalog is managed by Wakanda but binding is owned by hermes

module "bind_transformation_to_external_contractors" {
  source = "../../../modules/databricks/catalog-workspace-binding"

  catalog_name = "ctl_dev_transformation"
  workspace_id = var.external_contractors_workspace_id
  binding_type = "BINDING_TYPE_READ_ONLY"
}

# ==============================================================================
# CROSS-WORKSPACE SCHEMA PERMISSIONS
# ==============================================================================
# Grant permissions on ctl_dev_transformation schemas to external contractors
# These grants must be done from ctl-dev workspace since the catalog is owned here
# and is bound as READ_ONLY to ctl-external-contractors
#
# Uses account-level group name string directly (following Wakanda pattern)
# instead of data source lookup which only works for workspace-local groups
# NOTE: Catalog-level USE_CATALOG permission is granted via catalog module above

module "external_contractors_transformation_grants" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Do not create any schemas - only grant permissions on existing schemas
  schemas = {}

  # Grant read-only access to external contractors v4c group
  principals         = local.databricks_principals
  schema_permissions = local.external_contractors_transformation_grants

  depends_on = [
    module.catalog_creation_and_permissions
  ]
}
