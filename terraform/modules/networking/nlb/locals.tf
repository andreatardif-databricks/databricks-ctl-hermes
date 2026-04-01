# ==============================================================================
# LOCALS - Computed Values and Conditional Logic
# ==============================================================================

locals {
  # Resource naming — follows Hermes convention: project_name-environment-name
  name_prefix = "${var.project_name}-${var.environment}-${var.name}"

  # Listener configuration
  effective_listener_port     = var.listener_port != null ? var.listener_port : (var.enable_tls ? 443 : 80)
  effective_listener_protocol = var.enable_tls ? "TLS" : "TCP"

  # Health check defaults: HTTP requires a path, TCP does not
  health_check_protocol = upper(coalesce(var.health_check.protocol, "TCP"))
  health_check_port     = var.health_check.port != null ? tostring(var.health_check.port) : "traffic-port"

  # Merged tags applied to all resources
  base_tags = merge(
    var.common_tags,
    {
      Name        = local.name_prefix
      Environment = var.environment
      Project     = var.project_name
    }
  )
}
