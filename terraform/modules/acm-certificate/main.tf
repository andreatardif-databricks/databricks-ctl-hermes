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
# Certificate Validation
# ------------------------------------------------------------------------------
# Waits for the certificate to be validated. This resource blocks until ACM
# confirms the validation DNS records exist and the certificate is issued.
# Only created when wait_for_validation=true and validation FQDNs are provided.
# ------------------------------------------------------------------------------
resource "aws_acm_certificate_validation" "this" {
  count = var.wait_for_validation && var.validation_record_fqdns != null ? 1 : 0

  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = var.validation_record_fqdns

  timeouts {
    create = var.validation_timeout
  }
}
