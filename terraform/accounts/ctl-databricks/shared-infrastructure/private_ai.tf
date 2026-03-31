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

module "private_ai_cert" {
  source          = "../../../modules/acm-certificate"
  domain_name     = "private-ai.private.ctl-contractors.ctlinternal.org"
  route53_zone_id = var.private_ai_route53_zone_id
  common_tags     = var.common_tags
}
