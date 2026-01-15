# ==============================================================================
# AWS SSM PARAMETER STORE MODULE
# ==============================================================================
# Creates SSM parameters organized by service name with consistent naming:
#   /{workspace_name}/{service_name}/{parameter_name}
#
# Migrated from: wakanda/provisioning/terraform/common/aws-ssm-parameter/
# ==============================================================================

resource "aws_ssm_parameter" "this" {
  for_each = { for idx, param in local.flattened_parameters : idx => param }

  name        = each.value.name
  description = each.value.description
  type        = each.value.type
  value       = each.value.value
  tags        = each.value.tags
}
