# ==============================================================================
# PRIVATE AI GPU PROD — EC2 + NLB
# ==============================================================================
# Three g4dn.2xlarge GPU instances (NVIDIA T4, 16 GB VRAM) in the EKS VPC,
# behind an internal NLB. Matches the vendor's recommended instance type for
# GPU text workloads. The existing EKS cluster is untouched until PR 2.
#
# PR 1 scope: new resources only, no traffic. DNS cutover happens in PR 2.
# PR 2: update Databricks endpoint config / DNS to point at this NLB.
# PR 3: decommission EKS cluster via AWS CLI (no Terraform involved).
#
# Deployment workflow (day-2):
#   GHA deploy-private-ai-gpu.yaml → SSM send-command → systemctl restart private-ai
#   No SSH required; SSM agent is pre-installed on the Deep Learning AMI.
# ==============================================================================

# Resolve VPC CIDR dynamically — used for NLB ingress (PR 1 scope: same VPC).
# Cross-workspace CIDRs (ctl-prod, ctl-stage) are added in PR 2.
data "aws_vpc" "private_ai_gpu" {
  id = var.private_ai_gpu_vpc_id
}

# VPC interface endpoints (ecr.api, ecr.dkr, ssm, ssmmessages) use the
# ctl-prod default SG which allows self-referencing ingress only.
# Adding it to the EC2 instances makes them members of that SG,
# satisfying the endpoint SG rule — required for ECR pull and SSM.
# Confirmed during 2026-03-21 license incident: temp EC2 needed this SG for SSM.
data "aws_security_group" "private_ai_gpu_vpc_endpoints" {
  vpc_id = var.private_ai_gpu_vpc_id
  filter {
    name   = "group-name"
    values = ["ctl-prod-us-east-1-default-sg"]
  }
}

# Deep Learning Base GPU AMI — ships with NVIDIA drivers, Docker, and
# nvidia-container-toolkit. Eliminates manual driver installation in user-data.
locals {
  private_ai_gpu_ami_filter = {
    owners = ["amazon"]
    filters = [
      {
        name   = "name"
        values = ["Deep Learning Base OSS Nvidia Driver GPU AMI (Amazon Linux 2023) *"]
      },
      {
        name   = "state"
        values = ["available"]
      }
    ]
  }

  # IAM policy granting each EC2 instance access to its license secret.
  # Scoped to this specific secret ARN — not a wildcard.
  private_ai_gpu_secrets_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = aws_secretsmanager_secret.private_ai_gpu_license.arn
      }
    ]
  })
}

# ==============================================================================
# SECRETS MANAGER — License
# ==============================================================================
# The EKS deployment stores the license in a K8s ConfigMap (pai-license),
# mounted at /app/license/license.json at runtime. EC2 instances use
# Secrets Manager as the equivalent — same runtime-injection approach, no
# image rebuild needed for license rotation.
#
# IMPORTANT: Terraform creates the secret shell; the actual license.json
# content must be populated manually before the EC2 service can start:
#
#   aws secretsmanager put-secret-value \
#     --secret-id private-ai/gpu/prod/license \
#     --secret-string file://~/Downloads/license.json \
#     --region us-east-1
#
# Current license: ID 805 (tier: pro), expires 2027-03-22 04:00 UTC.
# For future rotation: update the secret value and run `systemctl restart private-ai`
# on each instance via SSM — no image rebuild, no Terraform apply.
resource "aws_secretsmanager_secret" "private_ai_gpu_license" {
  name        = "private-ai/gpu/prod/license"
  description = "Private AI license.json for GPU prod EC2 instances (replaces K8s ConfigMap pai-license)"

  tags = merge(var.common_tags, {
    Service = "private-ai-gpu"
    Stage   = "prod"
  })

  lifecycle {
    # Prevent Terraform from destroying or overwriting the secret value.
    # License updates are done via `aws secretsmanager put-secret-value` + service restart.
    prevent_destroy = true
  }
}

# ==============================================================================
# EC2 — three g4dn.2xlarge instances
# ==============================================================================

module "private_ai_gpu" {
  for_each = var.private_ai_gpu_subnet_ids

  source        = "../../../modules/compute/ec2"
  project_name  = "privacy"
  environment   = "ctl-databricks"
  instance_name = "private-ai-gpu-prod-${each.key}"
  instance_type = "g4dn.2xlarge"
  vpc_id        = var.private_ai_gpu_vpc_id
  subnet_id     = each.value

  ami_filter = local.private_ai_gpu_ami_filter

  # Vendor requires ≥ 100 GB disk; 150 GB provides headroom for image layers.
  root_volume_size = 150

  user_data_template_path = "${path.module}/user-data-gpu.sh.tftpl"
  user_data_template_vars = {
    ecr_registry = var.private_ai_ecr_registry
    ecr_repo     = var.private_ai_gpu_ecr_repo
    image_tag    = var.private_ai_gpu_image_tag
    aws_region   = var.aws_region
    secret_id    = aws_secretsmanager_secret.private_ai_gpu_license.name
  }

  # Add to VPC endpoint SG so instances can reach ecr.api, ecr.dkr, ssm,
  # ssmmessages endpoints (no internet access in this VPC — endpoints only).
  # Confirmed via 2026-03-21 incident: temp EC2 without this SG had no SSM.
  security_group_ids = [data.aws_security_group.private_ai_gpu_vpc_endpoints.id]

  # Ingress from NLB added below via module.private_ai_gpu_nlb_ingress
  # (breaks circular dependency between EC2 SG and NLB SG).
  security_group_ingress_rules = []

  security_group_egress_rules = [
    {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTPS for ECR pull and Private AI licensing phone-home"
    },
    {
      from_port   = 53
      to_port     = 53
      protocol    = "udp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "DNS resolution"
    }
  ]

  # Tags used by SSM Run Command to target these instances during deploy.
  additional_tags = {
    Service = "private-ai-gpu"
    Stage   = "prod"
  }

  additional_iam_policy_arns = [
    # Cross-account ECR pull: image lives in account 905418297396,
    # instances run in 135624721198. ECR repo policy in 905418297396 must
    # grant BatchGetImage / GetDownloadUrlForLayer to this instance role.
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  ]

  # Scoped Secrets Manager access — license.json only.
  custom_iam_policy_json = local.private_ai_gpu_secrets_policy
  custom_iam_policy_name = "private-ai-gpu-license-secret-access"

  common_tags = var.common_tags
}

# Add NLB → EC2 ingress after both modules exist (breaks circular dependency).
module "private_ai_gpu_nlb_ingress" {
  for_each = var.private_ai_gpu_subnet_ids
  source   = "../../../modules/networking/security_group"

  # rules_only_mode must be set explicitly because existing_security_group_id
  # is a computed value not known at plan time.
  rules_only_mode            = true
  existing_security_group_id = module.private_ai_gpu[each.key].security_group_id

  ingress_rules = [
    {
      description     = "Private AI traffic from NLB"
      from_port       = 8080
      to_port         = 8080
      protocol        = "tcp"
      security_groups = [module.private_ai_gpu_nlb.security_group_id]
    }
  ]
}

# ==============================================================================
# NLB — TCP:80 → TCP:8080 (no TLS)
# ==============================================================================
# No TLS: matches existing prod EKS NLB behavior (Databricks calls HTTP/80).
# Databricks pipelines resolve via the NLB DNS name directly in PR 1;
# DNS alias cutover (private-ai.private.ctl-prod.ctlinternal.org) happens in PR 2.

module "private_ai_gpu_nlb" {
  source       = "../../../modules/networking/nlb"
  project_name = "hermes"
  environment  = "ctl-databricks"
  name         = "gpu-prod" # hermes-ctl-databricks-gpu-prod = 30 chars (AWS NLB limit: 32)
  vpc_id       = var.private_ai_gpu_vpc_id
  subnet_ids   = distinct(values(var.private_ai_gpu_subnet_ids))

  enable_tls  = false # listener_port defaults to 80 when TLS is disabled
  target_port = 8080
  target_type = "instance"

  targets = [
    for key, instance in module.private_ai_gpu : { id = instance.instance_id }
  ]

  # PR 1: allow traffic from within the EKS VPC only (validation + soak).
  # PR 2: add ctl-prod and ctl-stage workspace CIDRs here before DNS cutover.
  allowed_cidr_blocks = [data.aws_vpc.private_ai_gpu.cidr_block]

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
