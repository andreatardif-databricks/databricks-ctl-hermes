output "fqdn" {
  description = "The FQDN of the Route53 record"
  value       = aws_route53_record.this.fqdn
}

output "name" {
  description = "The name of the Route53 record"
  value       = aws_route53_record.this.name
}
