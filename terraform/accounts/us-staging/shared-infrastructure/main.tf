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
          Sid    = "GetCtlStageDatadogApiKey"
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue"
          ]
          Resource = "arn:aws:secretsmanager:us-east-1:092841053073:secret:datadog/ctl-stage-us-east-1-datadog-api-key-IvVTp7"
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
