# ==============================================================================
# ACM CERTIFICATE MODULE - VARIABLES
# ==============================================================================

variable "domain_name" {
  description = "Domain name for the certificate"
  type        = string
}

variable "subject_alternative_names" {
  description = "Additional domain names for the certificate"
  type        = list(string)
  default     = []
}

variable "route53_zone_id" {
  description = "Route53 hosted zone ID. When set, the module creates the DNS validation records automatically."
  type        = string
  default     = null
}

variable "validation_record_fqdns" {
  description = "FQDNs of validation DNS records created externally. Used when route53_zone_id is not set."
  type        = list(string)
  default     = null
}

variable "wait_for_validation" {
  description = "Whether to wait for certificate validation to complete"
  type        = bool
  default     = true
}

variable "validation_timeout" {
  description = "Timeout for certificate validation"
  type        = string
  default     = "10m"
}

variable "common_tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
