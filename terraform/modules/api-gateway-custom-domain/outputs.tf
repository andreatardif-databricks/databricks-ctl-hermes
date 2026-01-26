# ==============================================================================
# API GATEWAY CUSTOM DOMAIN MODULE - OUTPUTS
# ==============================================================================

output "domain_name" {
  description = "The custom domain name"
  value       = aws_api_gateway_domain_name.this.domain_name
}

output "regional_domain_name" {
  description = "Regional domain name (target for DNS CNAME)"
  value       = aws_api_gateway_domain_name.this.regional_domain_name
}

output "regional_zone_id" {
  description = "Regional hosted zone ID (for Route53 alias records)"
  value       = aws_api_gateway_domain_name.this.regional_zone_id
}

output "cloudfront_domain_name" {
  description = "CloudFront domain name (for EDGE endpoints)"
  value       = aws_api_gateway_domain_name.this.cloudfront_domain_name
}

output "cloudfront_zone_id" {
  description = "CloudFront zone ID (for EDGE endpoints)"
  value       = aws_api_gateway_domain_name.this.cloudfront_zone_id
}
