# ==============================================================================
# LOCAL VALUES
# ==============================================================================

locals {
  # Naming convention: {workspace}-{service_name}-{function_name}
  lambda_function_name = "${var.workspace}-${var.service_name}-${var.lambda_function_name}"
  lambda_role_name     = "${var.workspace}-${var.service_name}-${var.lambda_function_name}-role"

  # Standard tags
  default_tags = {
    environment    = var.environment
    customer       = var.customer
    workspace_name = var.workspace_name
    workspace      = var.workspace
    managed_by     = "terraform"
    owner          = "data-engineering"
    service_name   = var.service_name
    repository     = "hermes"
  }
  tags = merge(local.default_tags, var.custom_tags)

  # SSM parameter ARNs with wildcard for GetParametersByPath
  ssm_base_arns = [
    for arn in coalesce(var.ssm_parameter_arns, []) :
    join("/", slice(split("/", arn), 0, length(split("/", arn)) - 1))
  ]
  ssm_wildcard_arn = length(local.ssm_base_arns) > 0 ? "${local.ssm_base_arns[0]}/*" : null
  ssm_parameter_arns = concat(
    coalesce(var.ssm_parameter_arns, []),
    local.ssm_wildcard_arn != null ? [local.ssm_wildcard_arn] : []
  )
}
