variable "name" {
  description = "Unique name of the cluster"
  type        = string
}

variable "resource_group_id" {
  description = "Resource group ID of the cluster"
  type        = string
}

variable "network_id" {
  description = "Network ID where cluster is placed"
  type        = string
}

variable "cloud_provider" {
  description = "Cloud provider where resources are created (aws, gcp, or azure)"
  type        = string

  validation {
    condition     = contains(["aws", "gcp", "azure"], var.cloud_provider)
    error_message = "Cloud provider must be one of: aws, gcp, azure."
  }
}

variable "region" {
  description = "Cloud provider region"
  type        = string
}

variable "cluster_type" {
  description = "Cluster type (dedicated or byoc)"
  type        = string

  validation {
    condition     = contains(["dedicated", "byoc"], var.cluster_type)
    error_message = "Cluster type must be either 'dedicated' or 'byoc'."
  }
}

variable "connection_type" {
  description = "Cluster connection type (public or private)"
  type        = string

  validation {
    condition     = contains(["public", "private"], var.connection_type)
    error_message = "Connection type must be either 'public' or 'private'."
  }
}

variable "throughput_tier" {
  description = "Usage tier of the cluster (e.g., tier-1-aws, tier-1-gcp)"
  type        = string
}

variable "zones" {
  description = "Zones of the cluster. Must be valid zones within the selected region."
  type        = list(string)

  validation {
    condition     = length(var.zones) >= 1 && length(var.zones) <= 3
    error_message = "Must specify 1-3 availability zones."
  }
}

variable "allow_deletion" {
  description = "Allows deletion of the cluster"
  type        = bool
  default     = false
}

variable "redpanda_version" {
  description = "Redpanda version of the cluster. If not specified, uses the latest stable version."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags placed on cloud resources"
  type        = map(string)
  default     = {}
}

variable "cluster_configuration" {
  description = "Custom cluster configuration properties"
  type        = map(any)
  default     = null
}

variable "aws_private_link" {
  description = "AWS PrivateLink configuration"
  type = object({
    enabled            = bool
    connect_console    = bool
    allowed_principals = list(string)
  })
  default = null
}

variable "azure_private_link" {
  description = "Azure Private Link configuration"
  type = object({
    enabled               = bool
    connect_console       = bool
    allowed_subscriptions = list(string)
  })
  default = null
}

variable "gcp_private_service_connect" {
  description = "GCP Private Service Connect configuration"
  type = object({
    enabled               = bool
    global_access_enabled = bool
    consumer_accept_list = list(object({
      source = string
    }))
  })
  default = null
}

variable "maintenance_window" {
  description = "Maintenance window configuration for the cluster"
  type = object({
    day_of_week = optional(string)
    hour_of_day = optional(number)
  })
  default = null
}

variable "timeouts" {
  description = "Timeout configuration for cluster operations"
  type = object({
    create = optional(string, "90m")
    update = optional(string, "90m")
    delete = optional(string, "90m")
  })
  default = null
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}
