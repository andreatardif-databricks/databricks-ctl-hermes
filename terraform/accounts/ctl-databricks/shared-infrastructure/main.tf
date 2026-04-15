# terraform/accounts/ctl-databricks/shared-infrastructure/main.tf
# Shared infrastructure for ctl-databricks account

# ==============================================================================
# DEPRECATED: Redpanda cross-account S3 bucket - SCHEDULED FOR DECOMMISSION
# ==============================================================================
# This bucket is being replaced by the bucket in the data-sandbox account.
# The lifecycle policy below will automatically delete objects after 90 days
# to facilitate clean migration. Once Redpanda is fully migrated and all
# data has been processed, this entire module block and lifecycle config
# should be removed.
#
# Migration Status: DEPRECATED - Redpanda now writes to data-sandbox bucket
# Decommission Date: TBD (after 90-day data retention period)
# ==============================================================================

# Redpanda cross-account S3 bucket for data ingestion
module "redpanda_ingest_bucket" {
  source = "../../../modules/storage"

  bucket_name         = var.redpanda_bucket_name
  enable_versioning   = false # Disabled per DMS best practice
  sse_algorithm       = "AES256"
  block_public_access = true

  # Lifecycle policy to auto-delete old data after 90 days
  # This ensures we don't accumulate stale data in the deprecated bucket
  lifecycle_rules = [
    {
      id      = "expire-old-redpanda-data"
      enabled = true
      expiration = {
        days = 90
      }
      filter = {
        prefix = ""
      }
      transition                    = null
      noncurrent_version_expiration = null
    }
  ]

  # Cross-account bucket policy
  # NOTE: Redpanda role statements removed — role was deleted in data-sandbox account
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Grant Databricks instance profile read access
      {
        Sid    = "AllowDatabricksListBucket"
        Effect = "Allow"
        Principal = {
          AWS = var.databricks_instance_profile_arn
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_bucket_name}"
      },
      # Grant Databricks instance profile read access to objects
      {
        Sid    = "AllowDatabricksReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = var.databricks_instance_profile_arn
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_bucket_name}/*"
      }
    ]
  })

  common_tags = var.common_tags
  bucket_tags = {
    Name          = "Redpanda Ingest Raw Bucket"
    Purpose       = "redpanda-cross-account-ingestion"
    SourceAccount = var.data_sandbox_account_id
  }
}

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL IAM ROLES
# ==============================================================================
# IAM roles that Unity Catalog Master Role assumes for cross-account S3 access

# Storage Credential Role: Redpanda Cross-Account S3 Access
module "uc_storage_credential_redpanda" {
  source = "../../../modules/iam/role"

  name = "databricks-uc-storage-credential-redpanda"

  # Custom trust policy for Unity Catalog Master Role with ExternalId condition
  # Unity Catalog requires the role to be self-assuming for credential validation
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Databricks Unity Catalog Master Role (us-east-1)
          AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            # External ID is your Databricks account ID
            "sts:ExternalId" = var.databricks_account_id
          }
        }
      },
      {
        # Allow the role to assume itself (required by Unity Catalog for validation)
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  # Inline policy: Direct S3 read access to redpanda bucket in data-sandbox
  # NOTE: Unity Catalog storage credentials do NOT support role chaining.
  # The role must have direct S3 permissions, not just AssumeRole permissions.
  inline_policies = {
    redpanda-s3-read-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "ListRedpandaBucket"
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Sid    = "ReadRedpandaObjects"
          Effect = "Allow"
          Action = [
            "s3:GetObject",
            "s3:GetObjectVersion"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda"
  })
}

# Storage Credential Role: Preprod Redpanda S3 Access (hermes-preprod-us-east-1-ctl-dev)
module "uc_storage_credential_redpanda_preprod" {
  source = "../../../modules/iam/role"

  name = "databricks-uc-storage-credential-redpanda-preprod"

  # Trust policy: UC Master Role + self-assuming (required by Unity Catalog for validation)
  # Self-assuming is conditionally added after first creation to avoid circular dependency
  # Set first_run = true for initial apply, then false for second apply
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
          }
          Action = "sts:AssumeRole"
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.databricks_account_id
            }
          }
        }
      ],
      var.first_run_preprod_redpanda ? [] : [
        {
          # Self-assuming — REQUIRED by Unity Catalog for credential validation
          # Only added after first apply to avoid circular dependency
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-preprod"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  # Inline policy: Direct S3 read access to preprod redpanda bucket (cross-account)
  inline_policies = {
    redpanda-preprod-s3-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid      = "ListRedpandaPreprodBucket"
          Effect   = "Allow"
          Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
          Resource = "arn:aws:s3:::${var.redpanda_preprod_dev_bucket_name}"
        },
        {
          Sid      = "ReadRedpandaPreprodObjects"
          Effect   = "Allow"
          Action   = ["s3:GetObject", "s3:GetObjectVersion"]
          Resource = "arn:aws:s3:::${var.redpanda_preprod_dev_bucket_name}/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda-preprod"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda-preprod"
  })
}

# Storage Credential Role: Prod Redpanda S3 Access (hermes-prod-us-east-1-ctl-prod)
module "uc_storage_credential_redpanda_prod" {
  source = "../../../modules/iam/role"

  name = "databricks-uc-storage-credential-redpanda-prod"

  # Trust policy: UC Master Role + self-assuming (required by Unity Catalog for validation)
  # Self-assuming is conditionally added after first creation to avoid circular dependency
  # Set first_run = true for initial apply, then false for second apply
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
          }
          Action = "sts:AssumeRole"
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.databricks_account_id
            }
          }
        }
      ],
      var.first_run_prod ? [] : [
        {
          # Self-assuming — REQUIRED by Unity Catalog for credential validation
          # Only added after first apply to avoid circular dependency
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-prod"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  # Inline policy: Direct S3 read access to prod redpanda bucket (cross-account, prod account 471112657116)
  inline_policies = {
    redpanda-prod-s3-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid      = "ListRedpandaProdBucket"
          Effect   = "Allow"
          Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
          Resource = "arn:aws:s3:::${var.redpanda_prod_bucket_name}"
        },
        {
          Sid      = "ReadRedpandaProdObjects"
          Effect   = "Allow"
          Action   = ["s3:GetObject", "s3:GetObjectVersion"]
          Resource = "arn:aws:s3:::${var.redpanda_prod_bucket_name}/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda-prod"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda-prod"
  })
}

# Storage Credential Role: PlatformDB Stage S3 Access (us-stage-platformdb-ingest-raw)
# Bucket is in the same ctl-databricks account (135624721198) — no cross-account bucket policy needed.
module "uc_storage_credential_platformdb_stage" {
  source = "../../../modules/iam/role"

  name = "databricks-uc-storage-credential-platformdb-stage"

  # Trust policy: UC Master Role + self-assuming (required by Unity Catalog for validation)
  # Self-assuming is conditionally added after first creation to avoid circular dependency
  # Set first_run_platformdb_stage = true for initial apply, then false for second apply
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
          }
          Action = "sts:AssumeRole"
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.databricks_account_id
            }
          }
        }
      ],
      var.first_run_platformdb_stage ? [] : [
        {
          # Self-assuming — REQUIRED by Unity Catalog for credential validation
          # Only added after first apply to avoid circular dependency
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-platformdb-stage"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  # Inline policy: S3 read access to us-stage-platformdb-ingest-raw (same account, no bucket policy needed)
  inline_policies = {
    platformdb-stage-s3-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid      = "ListPlatformdbStageBucket"
          Effect   = "Allow"
          Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
          Resource = "arn:aws:s3:::us-stage-platformdb-ingest-raw"
        },
        {
          Sid      = "ReadPlatformdbStageObjects"
          Effect   = "Allow"
          Action   = ["s3:GetObject", "s3:GetObjectVersion"]
          Resource = "arn:aws:s3:::us-stage-platformdb-ingest-raw/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-platformdb-stage"
    Purpose = "unity-catalog-storage-credential"
    Project = "platformdb-stage"
  })
}

# ==============================================================================
# UNITY CATALOG SERVICE CREDENTIAL IAM ROLE
# ==============================================================================
# IAM role for Unity Catalog Service Credential to access AWS services
# This is a SEPARATE role from Storage Credentials because Service Credentials
# use a different credential vending mechanism (no S3-path downscoping).
#
# Shared across all workspaces (ctl-dev, ctl-prod, etc.) — only the
# Databricks-side databricks_credential resource is created per workspace.

# ==============================================================================
# UNITY CATALOG SERVICE CREDENTIAL IAM ROLE — CHIMERA KMS DECRYPT
# ==============================================================================
# IAM role for Unity Catalog Service Credential to decrypt Chimera
# field-level encrypted data using per-affiliate KMS keys.
# DLT pipelines in ctl-databricks use this role to read encrypted fields
# from the Chimera database (VRD data, form submissions, follow-up prompts).
#
# Shared across all workspaces — the Databricks-side databricks_credential
# resource is created per workspace (ctl-dev, ctl-prod, etc.).

module "uc_service_credential_chimera_kms" {
  source = "../../../modules/iam/role"

  name = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-service-credentials-chimera-kms"

  # Trust policy: UC Master Role + self-assuming (required by Unity Catalog)
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
          }
          Action = "sts:AssumeRole"
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.databricks_account_id
            }
          }
        }
      ],
      var.first_run ? [] : [
        {
          # Self-assuming — REQUIRED by Unity Catalog for credential validation
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::135624721198:role/${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-service-credentials-chimera-kms"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  # Inline policy: KMS Decrypt + DescribeKey with ABAC tag conditions
  # Only created when key ARNs are provided — AWS rejects policy statements with empty Resource lists
  inline_policies = length(var.chimera_field_encryption_key_arns) > 0 ? {
    chimera-kms-decrypt = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "AllowChimeraFieldEncryptionDecrypt"
          Effect = "Allow"
          Action = [
            "kms:Decrypt",
            "kms:DescribeKey"
          ]
          Resource = var.chimera_field_encryption_key_arns
          Condition = {
            StringEquals = {
              "aws:ResourceTag/chimera:purpose"  = "field-encryption"
              "aws:ResourceTag/chimera:consumer" = "hermes-pipeline"
            }
          }
        }
      ]
    })
  } : {}

  tags = merge(var.common_tags, {
    Name    = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-service-credentials-chimera-kms"
    Purpose = "unity-catalog-service-credential"
  })
}

# ==============================================================================
# DATADOG API KEY SECRET - CTL-DEV WORKSPACE
# ==============================================================================
# Provisions the Datadog API key secret for the ctl-dev workspace.
# The actual API key value must be set manually after the initial apply:
#   aws secretsmanager put-secret-value \
#     --secret-id datadog/ctl-dev-us-east-1-datadog-api-key \
#     --secret-string "<api-key>"

module "datadog_ctl_dev_api_key" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "datadog/ctl-dev-us-east-1-datadog-api-key"
  secret_description = "Datadog API key for ctl-dev Databricks workspace (ctl-databricks account: 135624721198)"

  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "datadog-integration"
  common_tags          = var.common_tags
}

module "uc_service_credential_secrets" {
  source = "../../../modules/iam/role"

  name = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-service-credentials-secrets"

  # Trust policy: UC Master Role + self-assuming (required by Unity Catalog)
  # Note: Self-assuming is conditionally added after first creation to avoid circular dependency
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
          }
          Action = "sts:AssumeRole"
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.databricks_account_id
            }
          }
        }
      ],
      var.first_run_dev_service_credentials ? [] : [
        {
          # Self-assuming — REQUIRED by Unity Catalog for credential validation
          # Enforcement began Jan 20, 2025
          # Only added after first apply to avoid circular dependency
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::135624721198:role/${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-service-credentials-secrets"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  # Inline policy: Secrets Manager read access
  inline_policies = {
    secrets-manager-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "GetSecrets"
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue",
            "secretsmanager:GetResourcePolicy"
          ]
          # Scope to secrets with "ctl-dev-us-east-1" anywhere in the name,
          # plus the platformdb-test staging encryption key (DATA-1915)
          Resource = [
            "arn:aws:secretsmanager:us-east-1:135624721198:secret:*ctl-dev-us-east-1*",
            "arn:aws:secretsmanager:us-east-1:135624721198:secret:ETL/us-stage-encryption-key-*"
          ]
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "${lower(var.common_tags["Project"])}-${lower(var.common_tags["Environment"])}-service-credentials-secrets"
    Purpose = "unity-catalog-service-credential"
    Project = "secrets-access"
  })
}

# ==============================================================================
# DATADOG API KEY SECRET - CTL-PROD WORKSPACE
# ==============================================================================
# Provisions the Datadog API key secret placeholder for the ctl-prod workspace.
# The actual API key value must be set manually after the initial apply:
#   aws secretsmanager put-secret-value \
#     --secret-id datadog/ctl-prod-us-east-1-datadog-api-key \
#     --secret-string "<api-key>"

module "datadog_ctl_prod_api_key" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "datadog/ctl-prod-us-east-1-datadog-api-key"
  secret_description = "Datadog API key for ctl-prod Databricks workspace (ctl-databricks account: 135624721198)"

  # Value is managed manually — set via AWS console or CLI after first apply:
  #   aws secretsmanager put-secret-value \
  #     --secret-id datadog/ctl-prod-us-east-1-datadog-api-key \
  #     --secret-string "<api-key>"
  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "datadog-integration"
  common_tags          = var.common_tags
}

# ==============================================================================
# UNITY CATALOG SERVICE CREDENTIAL IAM ROLE - CTL-PROD WORKSPACE
# ==============================================================================
# IAM role for ctl-prod workspace to access AWS Secrets Manager.
# Separate from the dev role to scope access to prod secrets only.
#
# Two-step apply required (first_run_secrets_prod pattern):
#   Step 1: Apply with first_run_secrets_prod = true  → creates role without self-assume
#   Step 2: Apply with first_run_secrets_prod = false → adds self-assume (required by UC)

module "uc_service_credential_secrets_prod" {
  source = "../../../modules/iam/role"

  name = "hermes-ctl-prod-service-credentials-secrets"

  # Trust policy: UC Master Role + self-assuming (required by Unity Catalog)
  # Note: Self-assuming is conditionally added after first creation to avoid circular dependency
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
          }
          Action = "sts:AssumeRole"
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.databricks_account_id
            }
          }
        }
      ],
      var.first_run_secrets_prod ? [] : [
        {
          # Self-assuming — REQUIRED by Unity Catalog for credential validation
          # Enforcement began Jan 20, 2025
          # Only added after first apply to avoid circular dependency
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::135624721198:role/hermes-ctl-prod-service-credentials-secrets"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  # Inline policy: Secrets Manager read access scoped to ctl-prod secrets.
  # The *ctl-prod* wildcard covers both pipeline secrets and the Datadog API key
  # (datadog/ctl-prod-us-east-1-datadog-api-key).
  inline_policies = {
    secrets-manager-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "GetSecrets"
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue",
            "secretsmanager:GetResourcePolicy"
          ]
          Resource = "arn:aws:secretsmanager:us-east-1:135624721198:secret:*ctl-prod*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "hermes-ctl-prod-service-credentials-secrets"
    Purpose = "unity-catalog-service-credential"
    Project = "secrets-access"
  })
}
