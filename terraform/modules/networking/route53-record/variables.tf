variable "zone_id" {
  type        = string
  description = "Route53 hosted zone ID"
}

variable "name" {
  type        = string
  description = "DNS record name (e.g. api.example.com)"
}

variable "type" {
  type        = string
  description = "DNS record type (A, AAAA, CNAME, TXT, etc.)"
  default     = "A"
}

# Alias record (for AWS resources like NLBs, ALBs, CloudFront)
# Mutually exclusive with ttl + records.
variable "alias" {
  type = object({
    name                   = string
    zone_id                = string
    evaluate_target_health = bool
  })
  description = "Alias target for AWS resources. Mutually exclusive with ttl/records."
  default     = null
}

# Standard record fields (CNAME, TXT, etc.)
# Only used when alias is null.
variable "ttl" {
  type        = number
  description = "TTL in seconds. Only used for non-alias records."
  default     = 300
}

variable "records" {
  type        = list(string)
  description = "List of record values. Only used for non-alias records."
  default     = null
}

variable "allow_overwrite" {
  type        = bool
  description = "Whether to upsert an existing record instead of failing if it already exists."
  default     = false
}
