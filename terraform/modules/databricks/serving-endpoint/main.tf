/**
 * # Databricks Serving Endpoint Module
 *
 * Manages Databricks Model Serving endpoints and their permissions.
 * Supports two modes:
 * 1. Permission management on existing endpoints
 * 2. Creating new endpoints with full configuration
 *
 * ## Usage - Permission Management (Existing Endpoints)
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
 *
 * ## Usage - Create New Endpoint
 *
 * ```hcl
 * module "new_endpoint" {
 *   source = "../../../modules/databricks/serving-endpoint"
 *
 *   create_endpoint = true
 *   endpoint_name   = "my_model_endpoint"
 *   environment     = "prod"
 *   workspace       = "ctl-prod"
 *
 *   served_models = [{
 *     name                       = "my_model"
 *     entity_name                = "catalog.schema.model_name"
 *     entity_version             = "1"
 *     min_provisioned_throughput = 0
 *     max_provisioned_throughput = 3600
 *     scale_to_zero_enabled      = true
 *   }]
 *
 *   service_principal_id = module.sp.application_id
 *   permission_level     = "CAN_MANAGE"
 * }
 * ```
 */

# ==============================================================================
# DATABRICKS SERVING ENDPOINT MODULE
# ==============================================================================

# Create new endpoint WITH lifecycle ignore_changes (if create_endpoint = true AND ignore_served_models_changes = true)
resource "databricks_model_serving" "endpoint_with_ignore" {
  count = var.create_endpoint && var.ignore_served_models_changes ? 1 : 0

  name = var.endpoint_name

  config {
    dynamic "served_entities" {
      for_each = var.served_models
      content {
        name                       = served_entities.value.name
        entity_name                = served_entities.value.entity_name
        entity_version             = served_entities.value.entity_version
        workload_size              = lookup(served_entities.value, "workload_size", null)
        workload_type              = lookup(served_entities.value, "workload_type", null)
        min_provisioned_throughput = lookup(served_entities.value, "min_provisioned_throughput", null)
        max_provisioned_throughput = lookup(served_entities.value, "max_provisioned_throughput", null)
        scale_to_zero_enabled      = lookup(served_entities.value, "scale_to_zero_enabled", null)
      }
    }

    traffic_config {
      dynamic "routes" {
        for_each = var.served_models
        content {
          served_model_name  = routes.value.name
          traffic_percentage = lookup(routes.value, "traffic_percentage", 100)
        }
      }
    }

    dynamic "auto_capture_config" {
      for_each = var.auto_capture_config != null ? [var.auto_capture_config] : []
      content {
        catalog_name      = auto_capture_config.value.catalog_name
        schema_name       = auto_capture_config.value.schema_name
        table_name_prefix = auto_capture_config.value.table_name_prefix
        enabled           = auto_capture_config.value.enabled
      }
    }
  }

  dynamic "tags" {
    for_each = merge(
      {
        "environment" = var.environment
        "workspace"   = var.workspace
        "customer"    = var.customer
      },
      var.custom_tags
    )
    content {
      key   = tags.key
      value = tags.value
    }
  }

  timeouts {
    create = "60m"
    update = "60m"
  }

  lifecycle {
    ignore_changes = [config[0].served_entities]
  }
}

# Create new endpoint WITHOUT lifecycle ignore_changes (if create_endpoint = true AND ignore_served_models_changes = false)
resource "databricks_model_serving" "endpoint" {
  count = var.create_endpoint && !var.ignore_served_models_changes ? 1 : 0

  name = var.endpoint_name

  config {
    dynamic "served_entities" {
      for_each = var.served_models
      content {
        name                       = served_entities.value.name
        entity_name                = served_entities.value.entity_name
        entity_version             = served_entities.value.entity_version
        workload_size              = lookup(served_entities.value, "workload_size", null)
        workload_type              = lookup(served_entities.value, "workload_type", null)
        min_provisioned_throughput = lookup(served_entities.value, "min_provisioned_throughput", null)
        max_provisioned_throughput = lookup(served_entities.value, "max_provisioned_throughput", null)
        scale_to_zero_enabled      = lookup(served_entities.value, "scale_to_zero_enabled", null)
      }
    }

    traffic_config {
      dynamic "routes" {
        for_each = var.served_models
        content {
          served_model_name  = routes.value.name
          traffic_percentage = lookup(routes.value, "traffic_percentage", 100)
        }
      }
    }

    dynamic "auto_capture_config" {
      for_each = var.auto_capture_config != null ? [var.auto_capture_config] : []
      content {
        catalog_name      = auto_capture_config.value.catalog_name
        schema_name       = auto_capture_config.value.schema_name
        table_name_prefix = auto_capture_config.value.table_name_prefix
        enabled           = auto_capture_config.value.enabled
      }
    }
  }

  dynamic "tags" {
    for_each = merge(
      {
        "environment" = var.environment
        "workspace"   = var.workspace
        "customer"    = var.customer
      },
      var.custom_tags
    )
    content {
      key   = tags.key
      value = tags.value
    }
  }

  timeouts {
    create = "60m"
    update = "60m"
  }
}

# Look up existing endpoints (if create_endpoint = false)
data "databricks_serving_endpoints" "all" {
  count = var.create_endpoint ? 0 : 1
}

# Create a map of endpoint names to their IDs
locals {
  # If creating endpoint, use the created endpoint (either with or without ignore_changes)
  # Otherwise, look up existing endpoints
  created_endpoint_id = var.create_endpoint ? (
    var.ignore_served_models_changes ?
    databricks_model_serving.endpoint_with_ignore[0].serving_endpoint_id :
    databricks_model_serving.endpoint[0].serving_endpoint_id
  ) : null

  endpoint_map = var.create_endpoint ? {
    (var.endpoint_name) = local.created_endpoint_id
    } : {
    for endpoint in data.databricks_serving_endpoints.all[0].endpoints :
    endpoint.name => endpoint.id
  }

  # For create_endpoint mode, only manage the single created endpoint
  # For existing mode, manage all specified endpoint_names
  endpoints_to_manage = var.create_endpoint ? [var.endpoint_name] : var.endpoint_names
}

# Grant permissions on each endpoint
resource "databricks_permissions" "endpoint_access" {
  for_each = toset(local.endpoints_to_manage)

  serving_endpoint_id = local.endpoint_map[each.key]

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

  # Additional access controls (e.g., for preserving existing group permissions)
  dynamic "access_control" {
    for_each = var.additional_access_controls
    content {
      service_principal_name = access_control.value.service_principal_id
      group_name             = access_control.value.group_name
      user_name              = access_control.value.user_name
      permission_level       = access_control.value.permission_level
    }
  }
}
