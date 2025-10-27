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
