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

  # Flatten the nested secret structure into a list
  flattened_secrets = flatten([
    for svc in var.secrets : [
      for secret in svc.parameters : {
        # Naming: {workspace_name}/{service_name}/{secret_name}
        name          = "${var.workspace_name}/${svc.service_name}/${secret.name}"
        description   = "${secret.description}. Managed by Terraform"
        secret_string = secret.secret_string
        tags          = merge(local.default_tags, svc.custom_tags, var.custom_tags)
      }
    ]
  ])
}
