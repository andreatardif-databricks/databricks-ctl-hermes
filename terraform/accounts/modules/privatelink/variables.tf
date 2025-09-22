# terraform/accounts/modules/privatelink/variables.tf

variable "estuary_account_id" {
  description = "Estuary's AWS account ID"
  type        = string
  default     = "770785070253"
}

variable "vpc_id" {
  description = "VPC ID where PrivateLink services will be created"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for Network Load Balancers"
  type        = list(string)
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}

variable "require_acceptance" {
  description = "Whether VPC endpoint connections require acceptance"
  type        = bool
  default     = true
}

variable "create_nlb" {
  description = "Whether to create Network Load Balancers (set false if you already have them)"
  type        = bool
  default     = false
}

variable "service_configurations" {
  description = "Configuration for services to expose via PrivateLink"
  type = list(object({
    name              = string
    nlb_arn          = optional(string)  # Required if create_nlb = false
    port             = number
    protocol         = string  # TCP or UDP
    health_check_path = optional(string, "/health")
  }))
  default = []
}

variable "target_attachments" {
  description = "Target attachments for NLB target groups"
  type = list(object({
    service_index = number  # Index in service_configurations
    target_id     = string  # Instance ID, IP address, or ALB ARN
    port          = number
  }))
  default = []
}
