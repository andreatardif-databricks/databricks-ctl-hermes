# ==============================================================================
# CLOUDFLARE DNS RECORD MODULE - OUTPUTS
# ==============================================================================

output "record_id" {
  description = "The Cloudflare DNS record ID"
  value       = cloudflare_dns_record.this.id
}

output "hostname" {
  description = "The FQDN of the DNS record"
  value       = cloudflare_dns_record.this.hostname
}

output "zone_id" {
  description = "The Cloudflare zone ID"
  value       = local.zone_id
}
