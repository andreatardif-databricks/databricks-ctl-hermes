# terraform/accounts/us-staging/shared-infrastructure/main.tf
# Shared infrastructure for us-staging account (Databricks workspaces)

# ==============================================================================
# VPC INFRASTRUCTURE
# ==============================================================================
# Network infrastructure for Databricks workspaces in us-staging
# - Private subnets for Databricks cluster networking
# - NAT Gateway for outbound internet access
# - VPC Endpoints for S3, STS, Secrets Manager access

locals {
  service_credential_role_name = "${var.project_name}-${var.workspace_name}-${var.aws_region}-service-credentials-secrets"
}

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL IAM ROLE
# ==============================================================================
# IAM role assumed by Unity Catalog Master Role for cross-account S3 read access
# to hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw (preprod account, 533267194638)
#
# Two-step apply required (first_run pattern):
#   Step 1: Apply with first_run = true  → creates role without self-assume
#   Step 2: Apply with first_run = false → adds self-assume (required by UC for validation)

module "uc_storage_credential_redpanda_preprod_stage" {
  source = "../../../modules/iam/role"

  name = "databricks-uc-storage-credential-redpanda-preprod-stage"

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
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::092841053073:role/databricks-uc-storage-credential-redpanda-preprod-stage"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  inline_policies = {
    redpanda-preprod-stage-s3-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid      = "ListRedpandaPreprodStageBucket"
          Effect   = "Allow"
          Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
          Resource = "arn:aws:s3:::hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw"
        },
        {
          Sid      = "ReadRedpandaPreprodStageObjects"
          Effect   = "Allow"
          Action   = ["s3:GetObject", "s3:GetObjectVersion"]
          Resource = "arn:aws:s3:::hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda-preprod-stage"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda-preprod-stage"
  })
}

# ==============================================================================
# UNITY CATALOG SERVICE CREDENTIAL IAM ROLE
# ==============================================================================
# IAM role assumed by Unity Catalog Master Role for AWS Secrets Manager access
# in the us-staging account for the ctl-stage workspace.
#
# Two-step apply required (first_run pattern):
#   Step 1: Apply with first_run = true  → creates role without self-assume
#   Step 2: Apply with first_run = false → adds self-assume (required by UC for validation)

module "uc_service_credential_secrets" {
  source = "../../../modules/iam/role"

  name = local.service_credential_role_name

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
          Effect = "Allow"
          Principal = {
            AWS = "arn:aws:iam::092841053073:role/${local.service_credential_role_name}"
          }
          Action = "sts:AssumeRole"
        }
      ]
    )
  })

  inline_policies = {
    secrets-manager-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue",
            "secretsmanager:GetResourcePolicy"
          ]
          # Scope to secrets with "ctl-stage-us-east-1" anywhere in the name
          Resource = "arn:aws:secretsmanager:us-east-1:092841053073:secret:*ctl-stage-us-east-1*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = local.service_credential_role_name
    Purpose = "unity-catalog-service-credential"
    Project = "secrets-access"
  })
}

# ==============================================================================
# DATADOG API KEY SECRET - CTL-STAGE WORKSPACE
# ==============================================================================
# Provisions the Datadog API key secret for the ctl-stage workspace.
# The actual API key value must be set manually after the initial apply:
#   aws secretsmanager put-secret-value \
#     --secret-id datadog/ctl-stage-us-east-1-datadog-api-key \
#     --secret-string "<api-key>"

module "datadog_ctl_stage_api_key" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "datadog/ctl-stage-us-east-1-datadog-api-key"
  secret_description = "Datadog API key for ctl-stage Databricks workspace (us-staging account: 092841053073)"

  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "datadog-integration"
  common_tags          = var.common_tags
}

# ==============================================================================
# KMS KEY FOR RDS ADMIN SECRETS
# ==============================================================================
# Restricts decryption to the GHA sync-db-users role and SSO admin only.
# Even principals with broad secretsmanager:GetSecretValue can't read the
# secret without kms:Decrypt on this key.

module "rds_admin_kms_key" {
  source = "../../../modules/kms"

  alias_name  = "hermes-us-staging-rds-admin-secrets"
  description = "Encrypts RDS admin credentials for platform-db clusters in us-staging"

  additional_admin_arns = [
    # SSO admin - for manual access when needed
    "arn:aws:iam::092841053073:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_sso-administrator-access_00a14a042d3fa847",
    # GHA role - for sync-db-users workflow
    "arn:aws:iam::092841053073:role/hermes-us-east-1-github-actions",
  ]

  # Decrypt-only (no admin). The data-eng-debugger SSO role already has
  # secretsmanager:GetSecretValue scoped to hermes/* in us-staging via
  # the TRM inline policy; without decrypt on this key the read would fail.
  cross_account_decrypt_arns = [
    "arn:aws:iam::092841053073:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_sso-data-eng-debugger_30fa965096d657c2",
  ]

  common_tags = var.common_tags
  purpose_tag = "rds-admin-secret-encryption"
}

# ==============================================================================
# RDS ADMIN SECRETS - PLATFORM DB
# ==============================================================================
# Admin credentials for RDS Data API access. Values must be set manually
# after initial apply:
#
#   aws secretsmanager put-secret-value \
#     --secret-id hermes/rds-admin/platform-db-dev \
#     --secret-string '{"username":"platform","password":"<password>"}' \
#     --profile us-staging --region us-east-1
#
# Copy the password from the existing tmp/platform-db-dev-admin secret,
# then delete the tmp secret.

module "rds_admin_secret_platform_db_dev" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "hermes/rds-admin/platform-db-dev"
  secret_description = "Admin credentials for platform-db-us-east-1-dev (RDS Data API). Created by apasha."
  kms_key_id         = module.rds_admin_kms_key.key_arn

  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "rds-admin-credentials"
  common_tags = merge(var.common_tags, {
    CreatedBy = "apasha"
    Cluster   = "platform-db-us-east-1-dev"
  })
}

module "rds_admin_secret_platform_db_stage" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "hermes/rds-admin/platform-db-stage"
  secret_description = "Admin credentials for platform-db-us-east-1-stage (RDS Data API). Created by apasha."
  kms_key_id         = module.rds_admin_kms_key.key_arn

  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "rds-admin-credentials"
  common_tags = merge(var.common_tags, {
    CreatedBy = "apasha"
    Cluster   = "platform-db-us-east-1-stage"
  })
}

# ==============================================================================
# RDS USER DSN SECRETS - PLATFORM DB DEV
# ==============================================================================
# DSN secrets for MySQL users managed by sync-db-users GHA.
# Terraform creates the secret shell (PLACEHOLDER value, ignore_secret_changes = true).
# The GHA writes the real DSN on first sync after the user is created.
#
# These secrets use the same KMS key as the admin secrets above, which already
# grants kms:Decrypt to the GHA role (hermes-us-east-1-github-actions).

module "platform_db_dev_native_auth_ro_dsn" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "hermes-us-staging-platform-db-dev-native-auth-ro-dsn"
  secret_description = "DSN for platform_db_dev_native_auth_ro on platform-db-us-east-1-dev. CDC read-only, native auth. Value written by sync-db-users GHA."
  kms_key_id         = module.rds_admin_kms_key.key_arn

  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "rds-user-dsn"
  common_tags = merge(var.common_tags, {
    Cluster   = "platform-db-us-east-1-dev"
    DBUser    = "platform_db_dev_native_auth_ro"
    ManagedBy = "sync-db-users-gha"
  })
}

# ==============================================================================
# REDPANDA CDC IAM ROLE - PLATFORM DB DEV
# ==============================================================================
# Cross-account IAM role that allows the Redpanda Connect pipeline (running in
# preprod, 533267194638) to generate RDS IAM auth tokens for the platform-db-dev
# cluster in this account (us-staging, 092841053073).
#
# The Redpanda Connect pipeline role assumes this role, then uses rds-db:connect
# to authenticate to MySQL without a static password.

data "aws_rds_cluster" "platform_db_dev" {
  cluster_identifier = "platform-db-us-east-1-dev"
}

module "redpanda_platform_db_dev_cdc_iam" {
  source = "../../../modules/iam/role"

  name = "${var.project_name}-${var.environment}-${var.aws_region}-platform-db-dev-redpanda-cdc-iam"

  assumable_role_arns = [
    # Redpanda Connect pipeline service role in preprod (BYOC cluster)
    "arn:aws:iam::533267194638:role/redpanda-d6cb9k6mqido6iaocr5g-redpanda-connect-pipeline"
  ]

  inline_policies = {
    "rds-iam-connect" = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect   = "Allow"
          Action   = "rds-db:connect"
          Resource = "arn:aws:rds-db:${var.aws_region}:092841053073:dbuser:${data.aws_rds_cluster.platform_db_dev.cluster_resource_id}/redpanda_cdc_ro"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-platform-db-dev-redpanda-cdc-iam"
    Purpose = "redpanda-cdc-rds-iam-auth"
  })
}

module "vpc" {
  source = "../../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment

  vpc_cidr             = var.vpc_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
  public_subnet_cidrs  = var.public_subnet_cidrs

  enable_nat_gateway   = true
  single_nat_gateway   = true # Cost-saving for staging - use 1 NAT instead of 3
  enable_vpc_endpoints = true

  common_tags = var.common_tags

  # Databricks doesn't need custom Estuary ports
  estuary_custom_ports = []
}
