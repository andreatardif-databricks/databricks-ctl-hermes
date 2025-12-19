# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., dev, stage, production)"
  type        = string
}

variable "name" {
  description = "Name suffix for the security group (will be prefixed with project-environment)"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC where the security group will be created"
  type        = string
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "description" {
  description = "Description of the security group"
  type        = string
  default     = "Managed by Terraform"
}

variable "purpose" {
  description = "Purpose tag for the security group"
  type        = string
  default     = "general"
}

variable "ingress_rules" {
  description = <<-EOT
    List of ingress rules. Each rule should have:
    - description (optional): Description of the rule
    - from_port: Starting port
    - to_port: Ending port
    - protocol: Protocol (tcp, udp, icmp, or -1 for all)
    - cidr_blocks (optional): List of CIDR blocks
    - security_groups (optional): List of security group IDs (only first one is used)
    - self (optional): If true, allows traffic from resources in the same security group
  EOT
  type = list(object({
    description     = optional(string)
    from_port       = number
    to_port         = number
    protocol        = string
    cidr_blocks     = optional(list(string), [])
    security_groups = optional(list(string), [])
    self            = optional(bool, false)
  }))
  default = []
}

variable "egress_rules" {
  description = <<-EOT
    List of egress rules. Each rule should have:
    - description (optional): Description of the rule
    - from_port: Starting port
    - to_port: Ending port
    - protocol: Protocol (tcp, udp, icmp, or -1 for all)
    - cidr_blocks (optional): List of CIDR blocks
    - security_groups (optional): List of security group IDs (only first one is used)
    - self (optional): If true, allows traffic to resources in the same security group
  EOT
  type = list(object({
    description     = optional(string)
    from_port       = number
    to_port         = number
    protocol        = string
    cidr_blocks     = optional(list(string), [])
    security_groups = optional(list(string), [])
    self            = optional(bool, false)
  }))
  default = []
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
