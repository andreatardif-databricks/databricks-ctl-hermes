# ==============================================================================
# TERRAFORM STATE S3 BUCKET
# ==============================================================================
# Uses the shared storage module to create S3 bucket for Terraform state
# See: terraform/modules/storage/

locals {
  state_bucket_name = var.s3_bucket_name != null ? var.s3_bucket_name : "${var.project_name}-${var.environment}-terraform-state"
}

# Bucket policy to allow cross-account access from terraform-root-modules Spacelift
# The spacelift-integration role in shared-infra runs workspace-data stack which
# needs to read ctl-stage state to provide outputs for user-base stack
data "aws_iam_policy_document" "terraform_state_bucket_policy" {
  statement {
    sid    = "AllowTRMSpaceliftReadCtlStageState"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::905418297396:role/cicd/spacelift-integration"]
    }

    actions = [
      "s3:GetObject",
      "s3:ListBucket",
    ]

    resources = [
      "arn:aws:s3:::${local.state_bucket_name}",
      "arn:aws:s3:::${local.state_bucket_name}/accounts/us-staging/ctl-stage/*",
    ]
  }
}

module "terraform_state_bucket" {
  source = "../../modules/storage"

  bucket_name       = local.state_bucket_name
  enable_versioning = var.enable_s3_versioning
  sse_algorithm     = var.enable_kms_encryption ? "aws:kms" : "AES256"

  bucket_policy = data.aws_iam_policy_document.terraform_state_bucket_policy.json

  common_tags = local.common_tags
  bucket_tags = {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  }

  lifecycle_rules = var.enable_s3_lifecycle ? [
    {
      id      = "cleanup_old_versions"
      enabled = true
      noncurrent_version_expiration = {
        noncurrent_days = var.s3_noncurrent_version_expiration_days
      }
    }
  ] : []
}
