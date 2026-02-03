# ==============================================================================
# DATABRICKS SERVING ENDPOINT MODULE VARIABLES
# ==============================================================================

# ------------------------------------------------------------------------------
# Mode Selection
# ------------------------------------------------------------------------------

variable "create_endpoint" {
  description = "Whether to create a new endpoint (true) or manage permissions on existing endpoints (false)"
  type        = bool
  default     = false
}

# ------------------------------------------------------------------------------
# Endpoint Creation Variables (required if create_endpoint = true)
# ------------------------------------------------------------------------------

variable "endpoint_name" {
  description = "Name of the serving endpoint to create (required if create_endpoint = true)"
  type        = string
  default     = null
}

variable "environment" {
  description = "Environment (dev, stage, prod) - required if create_endpoint = true"
  type        = string
  default     = null
}

variable "workspace" {
  description = "Databricks workspace name - required if create_endpoint = true"
  type        = string
  default     = null
}

variable "customer" {
  description = "Customer name"
  type        = string
  default     = "ctl"
}

variable "served_models" {
  description = <<-DESC
    List of models to serve (required if create_endpoint = true).
    Each model must specify at least one configuration pattern (can specify both).
    
    Required fields:
    - name: Logical name for the served model
    - entity_name: Full Unity Catalog path (catalog.schema.model_name)
    - entity_version: Model version to serve
    
    Configuration pattern A (workload-based):
    - workload_size: Size of the workload (Small, Medium, Large)
    - workload_type: Type of workload (CPU, GPU_SMALL, GPU_LARGE, GPU_XLARGE_8, etc.)
    
    Configuration pattern B (throughput-based):
    - min_provisioned_throughput: Minimum throughput in tokens per second
    - max_provisioned_throughput: Maximum throughput in tokens per second
    - scale_to_zero_enabled: Whether to scale to zero when idle
    
    Note: Both patterns can be specified together. Databricks will use the appropriate settings.
    
    Optional:
    - traffic_percentage: Percentage of traffic to route (default 100)
  DESC
  type = list(object({
    name                       = string
    entity_name                = string
    entity_version             = string
    workload_size              = optional(string)
    workload_type              = optional(string)
    min_provisioned_throughput = optional(number)
    max_provisioned_throughput = optional(number)
    scale_to_zero_enabled      = optional(bool)
    traffic_percentage         = optional(number, 100)
  }))
  default = []

  validation {
    condition = alltrue([
      for model in var.served_models :
      (
        # Must have workload config OR throughput config (or both)
        (model.workload_size != null && model.workload_type != null) ||
        (model.min_provisioned_throughput != null && model.max_provisioned_throughput != null)
      ) ||
      length(var.served_models) == 0
    ])
    error_message = "Each served_model must specify at least one of: (workload_size + workload_type) OR (min_provisioned_throughput + max_provisioned_throughput). Both can be specified together."
  }
}

variable "auto_capture_config" {
  description = "Configuration for automatic capture of inference data"
  type = object({
    catalog_name      = string
    schema_name       = string
    table_name_prefix = string
    enabled           = bool
  })
  default = null
}

variable "custom_tags" {
  description = "Custom tags to apply to the endpoint"
  type        = map(string)
  default     = {}
}

variable "ignore_served_models_changes" {
  description = "Whether to ignore changes to served_models (allows DS to update via UI without Terraform drift)"
  type        = bool
  default     = false
}

# ------------------------------------------------------------------------------
# Permission Management Variables (used in both modes)
# ------------------------------------------------------------------------------

variable "endpoint_names" {
  description = "List of serving endpoint names to grant permissions on (required if create_endpoint = false)"
  type        = list(string)
  default     = []

  validation {
    condition     = length(var.endpoint_names) > 0 || var.create_endpoint
    error_message = "At least one endpoint name must be provided when create_endpoint = false."
  }
}

variable "permission_level" {
  description = "Permission level to grant. Valid values: CAN_VIEW, CAN_QUERY, CAN_MANAGE"
  type        = string
  default     = "CAN_QUERY"

  validation {
    condition     = contains(["CAN_VIEW", "CAN_QUERY", "CAN_MANAGE"], var.permission_level)
    error_message = "Permission level must be one of: CAN_VIEW, CAN_QUERY, CAN_MANAGE."
  }
}

variable "service_principal_id" {
  description = "Application ID of the service principal to grant access to. Mutually exclusive with group_name and user_name."
  type        = string
  default     = null
}

variable "group_name" {
  description = "Name of the group to grant access to. Mutually exclusive with service_principal_id and user_name."
  type        = string
  default     = null
}

variable "user_name" {
  description = "Email of the user to grant access to. Mutually exclusive with service_principal_id and group_name."
  type        = string
  default     = null
}

variable "additional_access_controls" {
  description = <<-EOT
    Additional access controls to apply to endpoints alongside the primary principal.
    Useful for preserving existing group permissions while adding service principals.
    
    Example:
    [
      {
        group_name = "data-science-team"
        permission_level = "CAN_MANAGE"
      }
    ]
  EOT
  type = list(object({
    service_principal_id = optional(string)
    group_name           = optional(string)
    user_name            = optional(string)
    permission_level     = string
  }))
  default = []
}
