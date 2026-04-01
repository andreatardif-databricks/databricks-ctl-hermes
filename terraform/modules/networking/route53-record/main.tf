# ==============================================================================
# ROUTE53 RECORD MODULE
# ==============================================================================
# General-purpose Route53 record supporting both alias records (A/AAAA pointing
# to AWS resources like NLBs, ALBs, CloudFront) and standard records (CNAME,
# TXT, etc.).
#
# Usage — alias record (e.g. NLB):
#   module "my_dns" {
#     source  = "../../modules/networking/route53-record"
#     zone_id = "Z123..."
#     name    = "api.example.com"
#     type    = "A"
#     alias = {
#       name                   = aws_lb.this.dns_name
#       zone_id                = aws_lb.this.zone_id
#       evaluate_target_health = true
#     }
#   }
#
# Usage — standard record (e.g. CNAME):
#   module "my_dns" {
#     source  = "../../modules/networking/route53-record"
#     zone_id = "Z123..."
#     name    = "www.example.com"
#     type    = "CNAME"
#     ttl     = 300
#     records = ["example.com"]
#   }
# ==============================================================================

resource "aws_route53_record" "this" {
  zone_id = var.zone_id
  name    = var.name
  type    = var.type

  allow_overwrite = var.allow_overwrite

  dynamic "alias" {
    for_each = var.alias != null ? [var.alias] : []
    content {
      name                   = alias.value.name
      zone_id                = alias.value.zone_id
      evaluate_target_health = alias.value.evaluate_target_health
    }
  }

  ttl     = var.alias == null ? var.ttl : null
  records = var.alias == null ? var.records : null
}
