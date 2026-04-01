# ==============================================================================
# ACM CERTIFICATE MODULE
# ==============================================================================
# Creates an ACM certificate with DNS validation method.
# Outputs validation records for the caller to create in their DNS provider.
# ==============================================================================

# ------------------------------------------------------------------------------
# ACM Certificate
# ------------------------------------------------------------------------------
# Creates a TLS certificate with DNS validation. The domain_validation_options
# output provides the DNS records that must be created to prove domain ownership.
# ------------------------------------------------------------------------------
resource "aws_acm_certificate" "this" {
  domain_name               = var.domain_name
  subject_alternative_names = var.subject_alternative_names
  validation_method         = "DNS"

  tags = merge(var.common_tags, {
    Name    = var.domain_name
    Purpose = "acm-certificate"
  })

  options {
    certificate_transparency_logging_preference = "ENABLED"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ------------------------------------------------------------------------------
# Route53 Validation Records (optional)
# ------------------------------------------------------------------------------
# Created automatically when route53_zone_id is provided. For other DNS
# providers, leave route53_zone_id unset and pass validation_record_fqdns
# after creating the records externally.
# ------------------------------------------------------------------------------
resource "aws_route53_record" "validation" {
  for_each = var.route53_zone_id != null ? {
    for dvo in aws_acm_certificate.this.domain_validation_options : dvo.domain_name => {
      name  = dvo.resource_record_name
      type  = dvo.resource_record_type
      value = dvo.resource_record_value
    }
  } : {}

  zone_id = var.route53_zone_id
  name    = each.value.name
  type    = each.value.type
  records = [each.value.value]
  ttl     = 60

  allow_overwrite = true
}

# ------------------------------------------------------------------------------
# Certificate Validation
# ------------------------------------------------------------------------------
# Waits for the certificate to be validated. This resource blocks until ACM
# confirms the validation DNS records exist and the certificate is issued.
# Created when wait_for_validation=true and either route53_zone_id is set
# (records created internally) or validation_record_fqdns are provided externally.
# ------------------------------------------------------------------------------
locals {
  effective_validation_fqdns = var.route53_zone_id != null ? [
    for r in aws_route53_record.validation : r.fqdn
  ] : var.validation_record_fqdns
}

resource "aws_acm_certificate_validation" "this" {
  count = var.wait_for_validation && local.effective_validation_fqdns != null ? 1 : 0

  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = local.effective_validation_fqdns

  timeouts {
    create = var.validation_timeout
  }
}
