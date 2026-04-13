# terraform/modules/vpc/variables.tf

variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for private subnets"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway instead of one per AZ (cost-saving for non-prod)"
  type        = bool
  default     = false
}

variable "enable_vpc_endpoints" {
  description = "Enable VPC endpoints for AWS services"
  type        = bool
  default     = true
}

variable "vpc_endpoints" {
  description = "Map of VPC endpoints to enable. Keys: s3, ec2, ssm, ssmmessages, ec2messages, sts, secretsmanager"
  type        = map(bool)
  default = {
    s3             = true
    ec2            = true
    ssm            = true
    ssmmessages    = true
    ec2messages    = true
    sts            = true
    secretsmanager = true
  }
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "public_subnet_tags" {
  description = "Additional tags to apply only to public subnets (e.g. kubernetes.io/role/elb=1 for ALB discovery)"
  type        = map(string)
  default     = {}
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to access Estuary resources"
  type        = list(string)
  default     = []
}

# Control whether to create Estuary-specific security group
variable "create_estuary_security_group" {
  description = "Whether to create Estuary security group (set to false for Redpanda-only deployments)"
  type        = bool
  default     = true
}

# Configurable custom ports for Estuary resources.
# We are using the most common port ranges (TCP 8080-8090). 

variable "estuary_custom_ports" {
  description = "List of custom port ranges/protocols that Estuary needs. Each entry is an object with from_port, to_port, protocol and an optional description."
  type = list(object({
    from_port   = number
    to_port     = number
    protocol    = string
    description = string
  }))
  default = [
    {
      from_port   = 8080
      to_port     = 8090
      protocol    = "tcp"
      description = "Estuary custom ports"
    }
  ]
}

# ==============================================================================
# EXISTING VPC MODE VARIABLES
# ==============================================================================
# These variables allow the module to work with an existing VPC rather than
# creating new VPC infrastructure. Useful for adding VPC endpoints to legacy
# VPCs that are managed outside Terraform.

variable "use_existing_vpc" {
  description = "If true, use an existing VPC instead of creating new VPC resources. Only VPC endpoints will be created."
  type        = bool
  default     = false
}

variable "existing_vpc_id" {
  description = "ID of existing VPC (required when use_existing_vpc = true)"
  type        = string
  default     = null
}

variable "existing_subnet_ids" {
  description = "List of existing subnet IDs for Interface VPC endpoints (required when use_existing_vpc = true)"
  type        = list(string)
  default     = []
}

variable "existing_route_table_ids" {
  description = "List of existing route table IDs for Gateway VPC endpoints (required when use_existing_vpc = true)"
  type        = list(string)
  default     = []
}

variable "existing_security_group_ids" {
  description = "List of existing security group IDs for VPC endpoints (required when use_existing_vpc = true)"
  type        = list(string)
  default     = []
}

variable "enable_private_dns" {
  description = "Enable private DNS for Interface VPC endpoints. Set to false if existing VPC lacks DNS support/hostnames."
  type        = bool
  default     = true
}
