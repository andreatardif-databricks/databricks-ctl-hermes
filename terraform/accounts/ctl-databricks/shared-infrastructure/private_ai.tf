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
# Two m7i.xlarge EC2 instances (Sapphire Rapids / AMX) behind an NLB.
# Serves both ctl-dev and ctl-external-contractors workspaces.
#
# Apply in two targeted steps to avoid cutting over DNS before health is verified:
#   Step 1: terraform apply -target=module.private_ai_1 -target=module.private_ai_2 \
#                           -target=module.private_ai_nlb
#           → validate NLB targets are 2/2 healthy
#   Step 2: terraform apply
#           → creates Route53 A record, cutting over traffic from Fargate to EC2
#
# Note on circular dependency: EC2 modules need the NLB SG ID for ingress rules,
# but the NLB needs EC2 instance IPs as targets. Broken by using separate
# aws_security_group_rule resources after both modules exist.
# ==============================================================================

# --- EC2 Instances ---

module "private_ai_1" {
  source        = "../../../modules/compute/ec2"
  project_name  = "privacy"
  environment   = "ctl-databricks"
  instance_name = "private-ai-1"
  instance_type = "m7i.xlarge"
  vpc_id        = var.private_ai_vpc_id
  subnet_id     = var.private_ai_subnet_ids[0]

  user_data_template_path = "${path.module}/user-data.sh.tftpl"
  user_data_template_vars = {
    ecr_registry = var.private_ai_ecr_registry
    ecr_repo     = "privacy-private-ai"
    image_tag    = var.private_ai_image_tag
    aws_region   = var.aws_region
  }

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

module "private_ai_2" {
  source        = "../../../modules/compute/ec2"
  project_name  = "privacy"
  environment   = "ctl-databricks"
  instance_name = "private-ai-2"
  instance_type = "m7i.xlarge"
  vpc_id        = var.private_ai_vpc_id
  subnet_id     = var.private_ai_subnet_ids[1]

  user_data_template_path = "${path.module}/user-data.sh.tftpl"
  user_data_template_vars = {
    ecr_registry = var.private_ai_ecr_registry
    ecr_repo     = "privacy-private-ai"
    image_tag    = var.private_ai_image_tag
    aws_region   = var.aws_region
  }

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
resource "aws_security_group_rule" "private_ai_1_from_nlb" {
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  source_security_group_id = module.private_ai_nlb.security_group_id
  security_group_id        = module.private_ai_1.security_group_id
  description              = "Private AI traffic from NLB"
}

resource "aws_security_group_rule" "private_ai_2_from_nlb" {
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  source_security_group_id = module.private_ai_nlb.security_group_id
  security_group_id        = module.private_ai_2.security_group_id
  description              = "Private AI traffic from NLB"
}

# --- NLB ---

module "private_ai_nlb" {
  source       = "../../../modules/networking/nlb"
  project_name = "privacy"
  environment  = "ctl-databricks"
  name         = "private-ai"
  vpc_id       = var.private_ai_vpc_id
  subnet_ids   = var.private_ai_subnet_ids

  enable_tls      = true
  certificate_arn = module.private_ai_cert.validated_certificate_arn
  target_port     = 8080
  target_type     = "ip"

  targets = [
    { id = module.private_ai_1.instance_private_ip },
    { id = module.private_ai_2.instance_private_ip },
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

# --- DNS ---

# A record pointing to the NLB — this is the traffic cutover moment.
# Apply only after NLB targets are confirmed 2/2 healthy (see step comments above).
resource "aws_route53_record" "private_ai" {
  zone_id = var.private_ai_route53_zone_id
  name    = "private-ai.private.ctl-dev.ctlinternal.org"
  type    = "A"

  alias {
    name                   = module.private_ai_nlb.lb_dns_name
    zone_id                = module.private_ai_nlb.lb_zone_id
    evaluate_target_health = true
  }
}

# Associate the ctl-dev Route53 zone with the contractors VPC so v4c clusters
# can resolve private-ai.private.ctl-dev.ctlinternal.org
resource "aws_route53_zone_association" "private_ai_contractors" {
  zone_id = var.private_ai_route53_zone_id
  vpc_id  = var.private_ai_contractors_vpc_id
}
