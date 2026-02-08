variable "name" {
  description = "Name of the network"
  type        = string
}

variable "resource_group_id" {
  description = "ID of the resource group in which to create the network"
  type        = string
}

variable "cloud_provider" {
  description = "Cloud provider where the network will be created (aws, gcp, or azure)"
  type        = string

  validation {
    condition     = contains(["aws", "gcp", "azure"], var.cloud_provider)
    error_message = "Cloud provider must be one of: aws, gcp, azure."
  }
}

variable "region" {
  description = "Region to create the network in"
  type        = string
}

variable "cluster_type" {
  description = "Type of cluster this network is associated with (dedicated or byoc)"
  type        = string

  validation {
    condition     = contains(["dedicated", "byoc"], var.cluster_type)
    error_message = "Cluster type must be either 'dedicated' or 'byoc'."
  }
}

variable "cidr_block" {
  description = "CIDR block to create the network in. Required for dedicated clusters. Cannot be used with customer_managed_resources."
  type        = string
  default     = null
}

variable "customer_managed_resources" {
  description = "Customer managed resources configuration for BYOC/BYOVPC"
  type = object({
    aws = optional(object({
      vpc = optional(object({
        arn = string
      }))
      private_subnets = optional(object({
        arns = list(string)
      }))
      dynamodb_table = optional(object({
        arn = string
      }))
      management_bucket = optional(object({
        arn = string
      }))
    }))
    gcp = optional(object({
      network_name       = string
      network_project_id = string
      management_bucket = optional(object({
        name = string
      }))
    }))
  })
  default = null
}

variable "timeouts" {
  description = "Timeout configuration for network operations"
  type = object({
    create = optional(string, "20m")
    delete = optional(string, "20m")
  })
  default = null
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}
