# ==============================================================================
# LOCAL VALUES
# ==============================================================================

locals {
  # Standard tags
  default_tags = {
    environment    = var.environment
    customer       = var.customer
    workspace_name = var.workspace_name
    workspace      = var.workspace
    managed_by     = "terraform"
    owner          = "data-engineering"
    repository     = "hermes"
  }

  # Flatten the nested parameter structure into a list
  flattened_parameters = flatten([
    for svc in var.ssm_parameters : [
      for param in svc.parameters : {
        # Naming: /{workspace_name}/{service_name}/{parameter_name}
        name        = "/${var.workspace_name}/${svc.service_name}/${param.name}"
        description = "${param.description}. Managed by Terraform"
        type        = lookup(param, "type", "String")
        value       = param.value
        tags        = merge(local.default_tags, svc.custom_tags, var.custom_tags)
      }
    ]
  ])
}
