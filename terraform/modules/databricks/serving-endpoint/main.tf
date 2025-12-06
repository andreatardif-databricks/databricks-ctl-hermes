/**
 * # Databricks Serving Endpoint Module
 *
 * Manages Databricks Model Serving endpoints and their permissions.
 * This module is designed to evolve with our MLOps ecosystem.
 *
 * ## Usage
 *
 * ```hcl
 * module "ml_team_endpoints" {
 *   source = "../../../modules/databricks/serving-endpoint"
 *
 *   endpoint_names       = ["conversation_monitoring", "summary", "texter_simulator"]
 *   service_principal_id = module.ml_team_service_principal.application_id
 *   permission_level     = "CAN_QUERY"
 * }
 * ```
 */

# ==============================================================================
# DATABRICKS SERVING ENDPOINT MODULE
# ==============================================================================

# Look up existing serving endpoints by name
data "databricks_serving_endpoint" "endpoints" {
  for_each = toset(var.endpoint_names)
  name     = each.value
}

# Grant permissions on each endpoint
resource "databricks_permissions" "endpoint_access" {
  for_each = toset(var.endpoint_names)

  serving_endpoint_id = data.databricks_serving_endpoint.endpoints[each.key].serving_endpoint_id

  dynamic "access_control" {
    for_each = var.service_principal_id != null ? [1] : []
    content {
      service_principal_name = var.service_principal_id
      permission_level       = var.permission_level
    }
  }

  dynamic "access_control" {
    for_each = var.group_name != null ? [1] : []
    content {
      group_name       = var.group_name
      permission_level = var.permission_level
    }
  }

  dynamic "access_control" {
    for_each = var.user_name != null ? [1] : []
    content {
      user_name        = var.user_name
      permission_level = var.permission_level
    }
  }
}
