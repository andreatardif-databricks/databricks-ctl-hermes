variable "estuary_account_id" {
  description = "Estuary's AWS account ID for cross-account access"
  type        = string
}

variable "estuary_external_id" {
  description = "External ID for Estuary cross-account role assumption"
  type        = string
}

variable "vpc_arn" {
  description = "ARN of the VPC for resource restrictions"
  type        = string
  default     = "*"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
