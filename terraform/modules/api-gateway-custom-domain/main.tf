# ==============================================================================
# API GATEWAY CUSTOM DOMAIN MODULE
# ==============================================================================
# Creates an API Gateway custom domain with base path mapping.
# Supports both REGIONAL and EDGE endpoint types.
# ==============================================================================

# ------------------------------------------------------------------------------
# Custom Domain Name
# ------------------------------------------------------------------------------
# Creates the custom domain in API Gateway. For REGIONAL endpoints, the domain
# uses a regional certificate and returns a regional_domain_name for DNS.
# For EDGE endpoints, it uses CloudFront and returns cloudfront_domain_name.
# ------------------------------------------------------------------------------
resource "aws_api_gateway_domain_name" "this" {
  domain_name     = var.domain_name
  security_policy = var.security_policy

  # Regional endpoint
  dynamic "endpoint_configuration" {
    for_each = var.endpoint_type == "REGIONAL" ? [1] : []
    content {
      types = ["REGIONAL"]
    }
  }
  regional_certificate_arn = var.endpoint_type == "REGIONAL" ? var.certificate_arn : null

  # Edge endpoint (CloudFront)
  certificate_arn = var.endpoint_type == "EDGE" ? var.certificate_arn : null

  tags = merge(var.common_tags, {
    Name    = var.domain_name
    Purpose = "api-gateway-custom-domain"
  })
}

# ------------------------------------------------------------------------------
# Base Path Mapping
# ------------------------------------------------------------------------------
# Maps the custom domain to a specific API Gateway stage. Requests to the
# custom domain are routed to the configured REST API and stage.
# ------------------------------------------------------------------------------
resource "aws_api_gateway_base_path_mapping" "this" {
  api_id      = var.rest_api_id
  stage_name  = var.stage_name
  domain_name = aws_api_gateway_domain_name.this.domain_name
  base_path   = var.base_path != "" ? var.base_path : null
}
