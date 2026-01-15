# ==============================================================================
# AWS SECRETS MANAGER MODULE
# ==============================================================================
# Creates Secrets Manager secrets organized by service name with consistent naming:
#   {workspace_name}/{service_name}/{secret_name}
#
# Migrated from: wakanda/provisioning/terraform/common/aws-secret-manager/
# ==============================================================================

resource "aws_secretsmanager_secret" "this" {
  for_each = { for idx, secret in local.flattened_secrets : idx => secret }

  name        = each.value.name
  description = each.value.description
  tags        = each.value.tags
}

resource "aws_secretsmanager_secret_version" "this" {
  for_each = { for idx, secret in local.flattened_secrets : idx => secret }

  secret_id     = aws_secretsmanager_secret.this[each.key].id
  secret_string = each.value.secret_string
}
