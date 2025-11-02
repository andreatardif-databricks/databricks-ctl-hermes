# terraform/modules/vpc-peering/variables.tf

variable "vpc_id" {
  description = "ID of the requester VPC (typically Estuary VPC)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the requester VPC"
  type        = string
}

variable "peer_vpc_id" {
  description = "ID of the accepter VPC (e.g., default VPC with Aurora)"
  type        = string
}

variable "peer_vpc_cidr" {
  description = "CIDR block of the accepter VPC"
  type        = string
}

variable "peer_owner_id" {
  description = "AWS account ID of the peer VPC owner (for cross-account peering). If not specified, assumes same account."
  type        = string
  default     = null
}

variable "peer_region" {
  description = "Region of the peer VPC (for cross-region peering). If not specified, assumes same region."
  type        = string
  default     = null
}

variable "peering_name" {
  description = "Name tag for the VPC peering connection"
  type        = string
}

variable "auto_accept" {
  description = "Automatically accept the peering connection (only works for same-account peering)"
  type        = bool
  default     = true
}

variable "requester_route_table_ids" {
  description = "List of route table IDs in the requester VPC to add routes to"
  type        = list(string)
}

variable "accepter_route_table_ids" {
  description = "List of route table IDs in the accepter VPC to add routes to"
  type        = list(string)
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "security_group_rules" {
  description = "List of security group rules to create for the peering connection"
  type = list(object({
    security_group_id = string
    type              = string # "ingress" or "egress"
    from_port         = number
    to_port           = number
    protocol          = string
    cidr_blocks       = list(string)
    description       = string
  }))
  default = []
}

variable "requester_allow_remote_dns_resolution" {
  description = "Whether to enable allow_remote_vpc_dns_resolution on the requester side"
  type        = bool
  default     = false
}
