# ==============================================================================
# CLOUDFLARE DNS RECORD MODULE - VARIABLES
# ==============================================================================

variable "zone_name" {
  description = "The Cloudflare zone (domain) name"
  type        = string
}

variable "name" {
  description = "DNS record name (e.g., 'api' for api.example.com, or '_validation' for validation records)"
  type        = string
}

variable "type" {
  description = "DNS record type (A, AAAA, CNAME, TXT, etc.)"
  type        = string
  validation {
    condition     = contains(["A", "AAAA", "CNAME", "TXT", "MX", "NS", "SRV", "CAA"], var.type)
    error_message = "Record type must be one of: A, AAAA, CNAME, TXT, MX, NS, SRV, CAA."
  }
}

variable "content" {
  description = "DNS record content (IP address, hostname, or text value)"
  type        = string
}

variable "ttl" {
  description = "TTL in seconds (1 = automatic when proxied)"
  type        = number
  default     = 60
}

variable "proxied" {
  description = <<-EOT
    Whether to proxy traffic through Cloudflare's network (orange cloud).
    When true: enables CDN caching, WAF protection, DDoS mitigation, and hides origin IP.
    When false: DNS-only mode (gray cloud), required for MX records, ACM validation, etc.
  EOT
  type        = bool
  default     = false
}

variable "comment" {
  description = "Comment for the DNS record"
  type        = string
  default     = ""
}
