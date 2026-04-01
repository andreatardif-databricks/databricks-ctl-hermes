# ==============================================================================
# ACM CERTIFICATE MODULE - OUTPUTS
# ==============================================================================

output "certificate_arn" {
  description = "ARN of the ACM certificate"
  value       = aws_acm_certificate.this.arn
}

output "validated_certificate_arn" {
  description = "ARN of the validated ACM certificate (use this for downstream resources)"
  value       = var.wait_for_validation && local.effective_validation_fqdns != null ? aws_acm_certificate_validation.this[0].certificate_arn : aws_acm_certificate.this.arn
}

output "certificate_status" {
  description = "Status of the certificate"
  value       = aws_acm_certificate.this.status
}

output "domain_validation_options" {
  description = "Domain validation options (use to create DNS records)"
  value = {
    for dvo in aws_acm_certificate.this.domain_validation_options : dvo.domain_name => {
      name  = dvo.resource_record_name
      type  = dvo.resource_record_type
      value = dvo.resource_record_value
    }
  }
}
