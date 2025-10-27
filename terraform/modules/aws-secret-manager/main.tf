# ==============================================================================
# AWS SECRETS MANAGER MODULE
# ==============================================================================
# Creates and manages secrets in AWS Secrets Manager with encryption and versioning

# KMS Key for encrypting secrets (optional - uses AWS managed key if not provided)
resource "aws_kms_key" "secrets" {
  count = var.create_kms_key ? 1 : 0

  description             = "KMS key for encrypting ${var.secret_name}"
  deletion_window_in_days = var.kms_deletion_window_days
  enable_key_rotation     = var.enable_key_rotation

  tags = merge(var.common_tags, {
    Name    = "${var.secret_name}-kms"
    Purpose = "secrets-encryption"
  })
}

resource "aws_kms_alias" "secrets" {
  count = var.create_kms_key ? 1 : 0

  name          = "alias/${replace(var.secret_name, "/", "-")}"
  target_key_id = aws_kms_key.secrets[0].key_id
}

# Secret resource
resource "aws_secretsmanager_secret" "this" {
  name                    = var.secret_name
  description             = var.secret_description
  kms_key_id              = var.create_kms_key ? aws_kms_key.secrets[0].arn : var.kms_key_id
  recovery_window_in_days = var.recovery_window_days

  tags = merge(var.common_tags, {
    Name    = var.secret_name
    Purpose = var.purpose_tag
  })
}

# Secret version with the actual secret value
resource "aws_secretsmanager_secret_version" "this" {
  secret_id     = aws_secretsmanager_secret.this.id
  secret_string = var.secret_value

  # Conditionally ignore changes based on variable
  dynamic "lifecycle" {
    for_each = var.ignore_secret_changes ? [1] : []
    content {
      ignore_changes = [secret_string]
    }
  }
}

# Optional: Secret rotation configuration
resource "aws_secretsmanager_secret_rotation" "this" {
  count = var.enable_rotation ? 1 : 0

  secret_id           = aws_secretsmanager_secret.this.id
  rotation_lambda_arn = var.rotation_lambda_arn

  rotation_rules {
    automatically_after_days = var.rotation_days
  }
}
