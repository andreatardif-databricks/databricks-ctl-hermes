# ==============================================================================
# PRIVATE AI — ACM CERTIFICATE
# ==============================================================================
# Provisions the TLS certificate for the shared Private AI DNS endpoint.
# Merged and applied early so the cert is ISSUED before PR 2b creates the NLB
# (which requires a validated certificate_arn).
#
# ACM DNS validation can take 5–30 minutes. Splitting here means it validates
# during PR 2b's review cycle rather than blocking its apply.
#
# PR 2b adds: EC2 instances, NLB, Route53 A record.
# ==============================================================================

resource "aws_acm_certificate" "private_ai" {
  domain_name       = "private-ai.private.ctl-contractors.ctlinternal.org"
  validation_method = "DNS"
  tags              = var.common_tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "private_ai_cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.private_ai.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  zone_id = var.private_ai_route53_zone_id
  name    = each.value.name
  type    = each.value.type
  records = [each.value.record]
  ttl     = 60
}

resource "aws_acm_certificate_validation" "private_ai" {
  certificate_arn         = aws_acm_certificate.private_ai.arn
  validation_record_fqdns = [for r in aws_route53_record.private_ai_cert_validation : r.fqdn]
}
