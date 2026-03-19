# terraform/modules/iam/chimera/chimera_cross_account_kms.tf
#
# Cross-account KMS decrypt access for Chimera field-encryption keys.
# Allows Hermes pipelines running in data-sandbox / ctl-databricks to
# decrypt field-level encrypted data from the Chimera database.

locals {
  field_encryption_kms_enabled = length(var.chimera_field_encryption_key_arns) > 0
}

# IAM policy for decrypting Chimera field-encryption data
resource "aws_iam_policy" "chimera_field_encryption_decrypt" {
  count = local.field_encryption_kms_enabled ? 1 : 0

  name        = "hermes-chimera-field-encryption-decrypt"
  description = "Allow decryption of Chimera field-level encrypted data using per-affiliate KMS keys"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowFieldEncryptionDecrypt"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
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

  tags = merge(var.common_tags, {
    Name        = "hermes-chimera-field-encryption-decrypt"
    Environment = "data-sandbox"
    Purpose     = "cross-account-kms-decrypt"
    Project     = "hermes"
  })
}

# Attach to the existing chimera DB access role
resource "aws_iam_role_policy_attachment" "chimera_field_encryption_decrypt" {
  count = local.field_encryption_kms_enabled ? 1 : 0

  role       = aws_iam_role.chimera_db_access.name
  policy_arn = aws_iam_policy.chimera_field_encryption_decrypt[0].arn
}
