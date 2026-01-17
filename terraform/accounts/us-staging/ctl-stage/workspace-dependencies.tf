# terraform/accounts/us-staging/ctl-stage/workspace-dependencies.tf
# Resources required by user-base module in terraform-root-modules

# ==============================================================================
# WORKSPACE AUTOMATION TOKEN SECRET
# ==============================================================================
# Store the workspace provisioning token in AWS Secrets Manager
# This token is used by the user-base module for workspace configuration

module "workspace_automation_token" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.aws_region}"
  secret_description = "Databricks workspace automation token for ${var.workspace_name}"

  secret_value = jsonencode({
    workspace_token = databricks_mws_workspaces.this.token[0].token_value
    workspace_host  = databricks_mws_workspaces.this.workspace_url
  })

  # Let Terraform manage the secret (rotate token via Terraform apply)
  ignore_secret_changes = false
  recovery_window_days  = 7

  purpose_tag = "databricks-workspace-automation"
  common_tags = var.common_tags

  depends_on = [databricks_mws_workspaces.this]
}

# ==============================================================================
# SECRET RESOURCE POLICY FOR CROSS-ACCOUNT ACCESS
# ==============================================================================
# The user-base Spacelift stack runs as iac-deployer role in ctl-databricks account
# but needs to read this secret in us-staging to configure the Databricks workspace.
# This policy grants cross-account read access to the secret.

resource "aws_secretsmanager_secret_policy" "workspace_automation_token" {
  secret_arn = module.workspace_automation_token.secret_arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCtlDatabricksIacDeployerRead"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/cicd/iac-deployer"
        }
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = "*"
      }
    ]
  })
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
