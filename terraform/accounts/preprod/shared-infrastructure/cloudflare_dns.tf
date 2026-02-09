# ==============================================================================
# AI SERVICES API CUSTOM DOMAIN - CLOUDFLARE DNS + ACM + API GATEWAY
# ==============================================================================
# Orchestrates resources to create:
# 1. ACM certificate for api.ai-services-dev.crisistextline.org
# 2. Cloudflare DNS records for certificate validation
# 3. API Gateway custom domain
# 4. Cloudflare CNAME pointing to API Gateway
# ==============================================================================

# ------------------------------------------------------------------------------
# Cloudflare Zone Lookup
# ------------------------------------------------------------------------------

data "cloudflare_zones" "crisistextline" {
  name = local.cloudflare_zone
}

locals {
  ai_api_domain      = "api.ai-services-dev.crisistextline.org"
  ai_api_subdomain   = "api.ai-services-dev"
  cloudflare_zone    = "crisistextline.org"
  cloudflare_zone_id = data.cloudflare_zones.crisistextline.result[0].id
  ai_api_stage       = "dev" # API Gateway stage for custom domain mapping
}

# ------------------------------------------------------------------------------
# Step 1: ACM Certificate
# ------------------------------------------------------------------------------

module "ai_api_certificate" {
  source = "../../../modules/acm-certificate"

  domain_name             = local.ai_api_domain
  wait_for_validation     = true
  validation_record_fqdns = [for r in cloudflare_dns_record.ai_api_cert_validation : "${r.name}.${local.cloudflare_zone}"]

  common_tags = var.common_tags
}

# ------------------------------------------------------------------------------
# Step 2: Certificate Validation DNS Records (Cloudflare)
# ------------------------------------------------------------------------------

resource "cloudflare_dns_record" "ai_api_cert_validation" {
  for_each = module.ai_api_certificate.domain_validation_options

  zone_id = local.cloudflare_zone_id
  name    = trimsuffix(each.value.name, ".${local.cloudflare_zone}.")
  type    = each.value.type
  content = trimsuffix(each.value.value, ".")
  ttl     = 60
  proxied = false # Must be false for ACM validation
  comment = "ACM validation for ${local.ai_api_domain}"
}

# ------------------------------------------------------------------------------
# Step 3: API Gateway Custom Domain
# ------------------------------------------------------------------------------

module "ai_api_custom_domain" {
  source = "../../../modules/api-gateway-custom-domain"

  domain_name     = local.ai_api_domain
  certificate_arn = module.ai_api_certificate.validated_certificate_arn
  rest_api_id     = module.convosim_api_gateway.rest_api_id
  stage_name      = local.ai_api_stage
  endpoint_type   = "REGIONAL"

  common_tags = var.common_tags
}

# ------------------------------------------------------------------------------
# Step 4: DNS CNAME to API Gateway
# ------------------------------------------------------------------------------

resource "cloudflare_dns_record" "ai_api_dns_cname" {
  zone_id = local.cloudflare_zone_id
  name    = local.ai_api_subdomain
  type    = "CNAME"
  content = module.ai_api_custom_domain.regional_domain_name
  ttl     = 60
  proxied = false # No Cloudflare proxy for now
  comment = "API Gateway endpoint for ${local.ai_api_domain}"
}
