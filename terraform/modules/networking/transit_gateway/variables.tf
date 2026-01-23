# terraform/modules/networking/transit_gateway/variables.tf

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., data-sandbox, dev, prod)"
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# Transit Gateway Configuration
variable "transit_gateway_id" {
  description = "ID of the shared Transit Gateway (tgw-0249a7fee2d516c33)"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC to attach to the Transit Gateway"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for the Transit Gateway attachment (use private subnets)"
  type        = list(string)
}

variable "route_table_ids" {
  description = "List of route table IDs where Transit Gateway routes should be added"
  type        = list(string)
}

# Chimera Network Configuration
variable "chimera_dev_cidr" {
  description = "CIDR block for chimera-dev VPC"
  type        = string
  default     = "10.23.0.0/16"
}

variable "chimera_stg_cidr" {
  description = "CIDR block for chimera-stg VPC"
  type        = string
  default     = "10.24.0.0/16"
}

variable "enable_chimera_stg_route" {
  description = "Whether to create a route to chimera-stg VPC"
  type        = bool
  default     = false
}

# Transit Gateway Options
variable "enable_ipv6" {
  description = "Enable IPv6 support for the Transit Gateway attachment"
  type        = bool
  default     = false
}

variable "transit_gateway_default_route_table_association" {
  description = "Whether to associate with the Transit Gateway default route table. Set to true for cross-account attachments (AWS defaults to true anyway)."
  type        = bool
  default     = true
}

variable "transit_gateway_default_route_table_propagation" {
  description = "Whether to propagate routes to the Transit Gateway default route table. Set to true for cross-account attachments (AWS defaults to true anyway)."
  type        = bool
  default     = true
}

variable "transit_gateway_route_table_id" {
  description = "ID of the Transit Gateway route table to associate with this attachment. If not specified, the attachment will not be associated with any route table."
  type        = string
  default     = null
}

# Additional Custom Routes
variable "additional_routes" {
  description = "Map of additional routes to create via Transit Gateway"
  type = map(object({
    route_table_id   = string
    destination_cidr = string
  }))
  default = {}
}
