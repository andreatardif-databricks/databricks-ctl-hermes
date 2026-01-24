# ==============================================================================
# KMS MODULE
# ==============================================================================
# Creates a Customer Managed KMS key with optional cross-account access policy.
# Use this for encrypting secrets, S3 buckets, or other resources that require
# cross-account access (AWS-managed keys don't support cross-account).

data "aws_caller_identity" "current" {}

locals {
  # Build the key policy with required statements
  key_policy_statements = concat(
    # Root account access - required for key administration
    [
      {
        Sid    = "EnableRootAccountAccess"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ],
    # Additional admin ARNs
    length(var.additional_admin_arns) > 0 ? [
      {
        Sid    = "AllowKeyAdministration"
        Effect = "Allow"
        Principal = {
          AWS = var.additional_admin_arns
        }
        Action = [
          "kms:Create*",
          "kms:Describe*",
          "kms:Enable*",
          "kms:List*",
          "kms:Put*",
          "kms:Update*",
          "kms:Revoke*",
          "kms:Disable*",
          "kms:Get*",
          "kms:Delete*",
          "kms:ScheduleKeyDeletion",
          "kms:CancelKeyDeletion"
        ]
        Resource = "*"
      }
    ] : [],
    # Cross-account decrypt access
    length(var.cross_account_decrypt_arns) > 0 ? [
      {
        Sid    = "AllowCrossAccountDecrypt"
        Effect = "Allow"
        Principal = {
          AWS = var.cross_account_decrypt_arns
        }
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ] : []
  )
}

resource "aws_kms_key" "this" {
  description             = var.description
  deletion_window_in_days = var.deletion_window_in_days
  enable_key_rotation     = var.enable_key_rotation

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = local.key_policy_statements
  })

  tags = merge(var.common_tags, {
    Name    = var.alias_name
    Purpose = var.purpose_tag
  })
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.alias_name}"
  target_key_id = aws_kms_key.this.key_id
}
