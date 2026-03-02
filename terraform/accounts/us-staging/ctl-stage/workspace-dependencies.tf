# terraform/accounts/us-staging/ctl-stage/workspace-dependencies.tf
# Resources required by user-base module in terraform-root-modules

# ==============================================================================
# KMS KEY FOR CROSS-ACCOUNT SECRET ACCESS
# ==============================================================================
# The default AWS-managed Secrets Manager key doesn't support cross-account access.
# This CMK allows the ctl-databricks iac-deployer role to decrypt the secret.

module "workspace_secrets_key" {
  source = "../../../modules/kms"

  description = "KMS key for ${var.workspace_name} workspace secrets (cross-account access)"
  alias_name  = "${var.workspace_name}-workspace-secrets"

  # Allow ctl-databricks iac-deployer role to decrypt secrets
  cross_account_decrypt_arns = [
    "arn:aws:iam::135624721198:role/cicd/iac-deployer"
  ]

  purpose_tag = "databricks-workspace-secrets"
  common_tags = var.common_tags
}

# ==============================================================================
# WORKSPACE AUTOMATION TOKEN SECRET
# ==============================================================================
# Store the workspace provisioning token in AWS Secrets Manager
# This token is used by the user-base module for workspace configuration

module "workspace_automation_token" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.aws_region}"
  secret_description = "Databricks workspace automation token for ${var.workspace_name}-${var.aws_region}"

  secret_value = jsonencode({
    workspace_token = databricks_mws_workspaces.this.token[0].token_value
    workspace_host  = databricks_mws_workspaces.this.workspace_url
  })

  # Let Terraform manage the secret (rotate token via Terraform apply)
  ignore_secret_changes = false
  recovery_window_days  = 7

  # Use CMK for cross-account access (default AWS-managed key doesn't support it)
  kms_key_id = module.workspace_secrets_key.key_arn

  # Cross-account access for ctl-databricks iac-deployer role
  # The user-base Spacelift stack runs in ctl-databricks but needs to read this secret
  cross_account_read_principals = [
    "arn:aws:iam::135624721198:role/cicd/iac-deployer"
  ]

  purpose_tag = "databricks-workspace-automation"
  common_tags = var.common_tags

  depends_on = [databricks_mws_workspaces.this]
}

# ==============================================================================
# WORKSPACE LIBRARY BUCKET
# ==============================================================================
# S3 bucket for storing workspace libraries (wheels, JARs, etc.)
# Used by CI/CD pipelines to upload libraries for Databricks jobs

module "workspace_library_bucket" {
  source = "../../../modules/storage"

  bucket_name       = "${var.workspace_name}-library"
  enable_versioning = true
  sse_algorithm     = "AES256"

  common_tags = var.common_tags
  bucket_tags = {
    Name    = "${var.workspace_name}-library"
    Purpose = "databricks-workspace-libraries"
  }
}

# ==============================================================================
# LIBRARY BUCKET IAM POLICY
# ==============================================================================
# IAM policy granting read/write access to the library bucket
# Attached to instance profiles and CI/CD roles

module "workspace_library_bucket_policy" {
  source = "../../../modules/iam/policy"

  name        = "${var.workspace_name}-library-bucket-access"
  description = "Policy granting access to ${var.workspace_name} library bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = module.workspace_library_bucket.bucket_arn
      },
      {
        Sid    = "ObjectAccess"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:DeleteObject"
        ]
        Resource = "${module.workspace_library_bucket.bucket_arn}/*"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.workspace_name}-library-bucket-access"
    Purpose = "databricks-library-access"
  })
}
