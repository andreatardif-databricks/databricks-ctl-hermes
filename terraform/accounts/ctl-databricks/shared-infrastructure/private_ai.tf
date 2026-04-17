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
  domain_name     = "private-ai.private.ctl-dev.ctlinternal.org"
  route53_zone_id = var.private_ai_route53_zone_id
  common_tags     = var.common_tags
}

# ==============================================================================
# PRIVATE AI COMPUTE — EC2 + NLB
# ==============================================================================
# Two EC2 instances (both in us-east-1a) behind an NLB, named node-a / node-b.
# Serves both ctl-dev and ctl-external-contractors workspaces.
#
# Applied in two steps to avoid cutting over DNS before health was verified:
#   Step 1 (done): terraform apply -target=module.private_ai -target=module.private_ai_nlb
#                  → NLB targets confirmed 2/2 healthy
#   Step 2 (this PR): full apply adds module.private_ai_dns
#                     → cuts over Route53 A record from Fargate ALB to EC2 NLB
#
# To add/remove instances: update private_ai_subnet_ids in terraform.tfvars.
#
# Note on circular dependency: EC2 modules need the NLB SG ID for ingress rules,
# but the NLB needs EC2 instance IPs as targets. Broken by using separate
# aws_security_group_rule resources after both modules exist.
# ==============================================================================

# --- EC2 Instances (one per AZ) ---

# The VPC interface endpoints (ecr.api, ecr.dkr, ssm, ssmmessages) use the
# default SG which allows self-referencing ingress only. Adding it to the EC2
# instances makes them members of that SG, satisfying the endpoint SG rule and
# allowing Docker ECR login and SSM connectivity.
data "aws_security_group" "vpc_endpoints" {
  vpc_id = var.private_ai_vpc_id
  filter {
    name   = "group-name"
    values = ["ctl-dev-us-east-1-default-sg"]
  }
}

module "private_ai" {
  for_each = var.private_ai_subnet_ids

  source        = "../../../modules/compute/ec2"
  project_name  = "privacy"
  environment   = "ctl-databricks"
  instance_name = "private-ai-${each.key}"
  instance_type = "m7i.xlarge"
  vpc_id        = var.private_ai_vpc_id
  subnet_id     = each.value

  user_data_template_path = "${path.module}/user-data.sh.tftpl"
  user_data_template_vars = {
    ecr_registry = var.private_ai_ecr_registry
    ecr_repo     = "privacy-private-ai"
    image_tag    = var.private_ai_image_tag
    aws_region   = var.aws_region
  }

  # Allow access to VPC interface endpoints (ecr.api, ecr.dkr, ssm, ssmmessages)
  # which restrict ingress to members of the default SG.
  security_group_ids = [data.aws_security_group.vpc_endpoints.id]

  # Ingress from NLB added below via aws_security_group_rule (breaks circular dep)
  security_group_ingress_rules = []

  security_group_egress_rules = [
    {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTPS for ECR pull and Private AI licensing"
    },
    {
      from_port   = 53
      to_port     = 53
      protocol    = "udp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "DNS resolution"
    }
  ]

  additional_iam_policy_arns = [
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  ]

  common_tags = var.common_tags
}

# Add NLB → EC2 ingress rules after both modules exist (breaks circular dependency)
module "private_ai_nlb_ingress" {
  for_each = var.private_ai_subnet_ids
  source   = "../../../modules/networking/security_group"

  # rules_only_mode must be set explicitly (not inferred) because
  # existing_security_group_id is a computed value not known at plan time
  rules_only_mode            = true
  existing_security_group_id = module.private_ai[each.key].security_group_id

  ingress_rules = [
    {
      description     = "Private AI traffic from NLB"
      from_port       = 8080
      to_port         = 8080
      protocol        = "tcp"
      security_groups = [module.private_ai_nlb.security_group_id]
    }
  ]
}

# --- NLB ---

module "private_ai_nlb" {
  source       = "../../../modules/networking/nlb"
  project_name = "hermes" # "privacy-ctl-databricks-private-ai" = 33 chars > 32 limit; "hermes-ctl-databricks-private-ai" = 32
  environment  = "ctl-databricks"
  name         = "private-ai"
  vpc_id       = var.private_ai_vpc_id
  subnet_ids   = distinct(values(var.private_ai_subnet_ids))

  enable_tls      = true
  certificate_arn = module.private_ai_cert.validated_certificate_arn
  target_port     = 8080
  target_type     = "ip"

  targets = [
    for az, instance in module.private_ai : { id = instance.instance_private_ip }
  ]

  # Allow traffic from both workspace VPCs
  allowed_cidr_blocks = [
    "10.171.0.0/16", # ctl-dev VPC
    "10.201.0.0/16", # ctl-contractors VPC
  ]

  health_check = {
    protocol            = "HTTP"
    port                = 8080
    path                = "/healthz"
    interval            = 30
    timeout             = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  common_tags = var.common_tags
}

# --- DNS cutover ---

# A record pointing to the NLB. Applied after confirming NLB targets are 2/2 healthy.
# Note: aws_route53_zone_association is not needed — ctl-dev.ctlinternal.org is
# a public hosted zone, resolvable from any VPC without explicit association.
module "private_ai_dns" {
  source          = "../../../modules/networking/route53-record"
  zone_id         = var.private_ai_route53_zone_id
  name            = "private-ai.private.ctl-dev.ctlinternal.org"
  type            = "A"
  allow_overwrite = true
  alias = {
    name                   = module.private_ai_nlb.lb_dns_name
    zone_id                = module.private_ai_nlb.lb_zone_id
    evaluate_target_health = true
  }
}
