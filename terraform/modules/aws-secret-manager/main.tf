# ==============================================================================
# AWS SECRETS MANAGER MODULE
# ==============================================================================
# Creates and manages secrets in AWS Secrets Manager with encryption and versioning

# Secret resource
resource "aws_secretsmanager_secret" "this" {
  name                    = var.secret_name
  description             = var.secret_description
  recovery_window_in_days = var.recovery_window_days

  tags = merge(var.common_tags, {
    Name    = var.secret_name
    Purpose = var.purpose_tag
  })
}

# Secret version with the actual secret value
# Two resources are needed because lifecycle blocks cannot be dynamic

# Version with ignore_changes (when secret is managed externally)
resource "aws_secretsmanager_secret_version" "this_ignore_changes" {
  count = var.ignore_secret_changes ? 1 : 0

  secret_id     = aws_secretsmanager_secret.this.id
  secret_string = var.secret_value

  lifecycle {
    ignore_changes = [secret_string]
  }
}

# Version without ignore_changes (when Terraform manages the secret)
resource "aws_secretsmanager_secret_version" "this" {
  count = var.ignore_secret_changes ? 0 : 1

  secret_id     = aws_secretsmanager_secret.this.id
  secret_string = var.secret_value
}
