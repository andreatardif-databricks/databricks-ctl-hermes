# ==============================================================================
# CLOUDFLARE DNS RECORD MODULE
# ==============================================================================
# Creates a single DNS record in Cloudflare. Building block for any DNS need.
# Supports all common record types and Cloudflare proxy configuration.
# ==============================================================================

# ------------------------------------------------------------------------------
# Zone Lookup
# ------------------------------------------------------------------------------
# Retrieves the Cloudflare zone ID from the zone name. The zone must already
# exist in Cloudflare and be accessible by the configured API token.
# ------------------------------------------------------------------------------
data "cloudflare_zones" "this" {
  name = var.zone_name
}

locals {
  zone_id = data.cloudflare_zones.this.result[0].id
}

# ------------------------------------------------------------------------------
# DNS Record
# ------------------------------------------------------------------------------
# Creates the DNS record in the specified zone.
#
# Proxied Flag Behavior:
# - proxied = true:  Traffic routes through Cloudflare's network, enabling:
#                    - CDN caching for faster content delivery
#                    - WAF protection against attacks (DDoS, SQL injection, etc.)
#                    - SSL/TLS termination at Cloudflare edge
#                    - Analytics and traffic insights
#                    - TTL is automatically set to 1 (managed by Cloudflare)
#                    - Origin IP is hidden from public DNS queries
#
# - proxied = false: DNS-only mode (gray cloud in Cloudflare dashboard):
#                    - Direct DNS resolution to the origin server
#                    - Required for: MX records, ACM certificate validation,
#                      non-HTTP services, or when origin IP must be exposed
#                    - Custom TTL values are honored
# ------------------------------------------------------------------------------
resource "cloudflare_dns_record" "this" {
  zone_id = local.zone_id
  name    = var.name
  type    = var.type
  content = var.content
  ttl     = var.proxied ? 1 : var.ttl # TTL=1 is automatic when proxied
  proxied = var.proxied
  comment = var.comment != "" ? var.comment : null
}
