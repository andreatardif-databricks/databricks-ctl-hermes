locals {
  user_name = var.create_user ? aws_iam_user.this[0].name : var.existing_user_name
}

# Create the IAM user
resource "aws_iam_user" "this" {
  count = var.create_user ? 1 : 0

  name = var.name
  path = var.path
  tags = var.tags
}

# Attach managed policies to the user
resource "aws_iam_user_policy_attachment" "attachments" {
  for_each = var.policy_arns

  user       = local.user_name
  policy_arn = each.value
}

# Attach inline policies to the user
resource "aws_iam_user_policy" "inline" {
  for_each = var.inline_policies

  name   = each.key
  user   = local.user_name
  policy = each.value
}

# Create access key for the user
resource "aws_iam_access_key" "this" {
  count = var.create_access_key ? 1 : 0

  user = local.user_name
}

# Store access key ID in Secrets Manager
module "access_key_id_secret" {
  count = var.create_access_key ? 1 : 0

  source = "../../aws-secret-manager"

  secret_name           = "${var.secret_path}/${local.user_name}/access-key-id"
  secret_description    = "Access Key ID for IAM user ${local.user_name}"
  secret_value          = aws_iam_access_key.this[0].id
  recovery_window_days  = var.secret_recovery_window_in_days
  ignore_secret_changes = false # Terraform manages this secret
  purpose_tag           = "iam-access-key-id"

  common_tags = merge(
    var.tags,
    {
      Name       = "${var.name}-access-key-id"
      ManagedBy  = "terraform"
      SecretType = "iam-access-key-id"
    }
  )
}

# Store secret access key in Secrets Manager
module "secret_access_key_secret" {
  count = var.create_access_key ? 1 : 0

  source = "../../aws-secret-manager"

  secret_name           = "${var.secret_path}/${local.user_name}/secret-access-key"
  secret_description    = "Secret Access Key for IAM user ${local.user_name}"
  secret_value          = aws_iam_access_key.this[0].secret
  recovery_window_days  = var.secret_recovery_window_in_days
  ignore_secret_changes = false # Terraform manages this secret
  purpose_tag           = "iam-secret-access-key"

  common_tags = merge(
    var.tags,
    {
      Name       = "${var.name}-secret-access-key"
      ManagedBy  = "terraform"
      SecretType = "iam-secret-access-key"
    }
  )
}
