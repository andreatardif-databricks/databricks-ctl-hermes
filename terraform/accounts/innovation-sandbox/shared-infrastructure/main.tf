# terraform/accounts/innovation-sandbox/shared-infrastructure/main.tf

###############################################################################
# Locals
###############################################################################

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  # Must match the Helm chart values.yaml hardcoded database.name / database.user
  db_name     = "dora_metrics"
  db_username = "dora"
}

###############################################################################
# VPC
###############################################################################

module "vpc" {
  source = "../../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment

  vpc_cidr             = var.vpc_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
  public_subnet_cidrs  = var.public_subnet_cidrs

  enable_nat_gateway = true
  single_nat_gateway = true # cost optimisation for sandbox

  # Required by AWS Load Balancer Controller to discover subnets for internet-facing ALBs
  public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }

  enable_vpc_endpoints = true
  vpc_endpoints = {
    s3             = true
    ec2            = true
    ssm            = true
    ssmmessages    = true
    ec2messages    = true
    sts            = true
    secretsmanager = true
  }

  create_estuary_security_group = false

  common_tags = var.common_tags
}

###############################################################################
# EKS Cluster
###############################################################################

module "eks" {
  source = "../../../modules/compute/eks"

  project_name = var.project_name
  environment  = var.environment

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnet_ids

  cluster_version = var.eks_cluster_version

  # Restrict public API access to known CIDRs rather than leaving it fully open
  cluster_endpoint_public_access       = true
  cluster_endpoint_private_access      = true
  cluster_endpoint_public_access_cidrs = var.eks_public_access_cidrs

  enable_cluster_encryption = true

  # API_AND_CONFIG_MAP enables EKS Access Entries. Irreversible once applied.
  authentication_mode = "API_AND_CONFIG_MAP"

  # Grant the GHA role cluster-admin so the bootstrap workflow can run
  # helm and kubectl commands (install-eso, apply-secret-store, install-reloader).
  access_entries = {
    github-actions = {
      principal_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/hermes-us-east-1-github-actions"
      policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    }
  }

  cluster_enabled_log_types  = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
  cluster_log_retention_days = 30

  # EBS CSI driver is required for PersistentVolumeClaims
  enable_aws_ebs_csi_driver = true
  enable_vpc_cni            = true
  enable_coredns            = true
  enable_kube_proxy         = true

  node_groups = {
    api = {
      desired_size   = 2
      min_size       = 1
      max_size       = 3
      instance_types = ["t3.medium"]
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
      labels = {
        role = "api"
      }
      taints = []
    }
    jobs = {
      desired_size   = 1
      min_size       = 1
      max_size       = 2
      instance_types = ["t3.medium"]
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
      labels = {
        role = "jobs"
      }
      taints = []
    }
  }

  common_tags = var.common_tags
}

###############################################################################
# Security Group — RDS PostgreSQL (allows EKS nodes on port 5432)
###############################################################################

module "rds_sg" {
  source = "../../../modules/networking/security_group"

  project_name = var.project_name
  environment  = var.environment
  name         = "${local.name_prefix}-rds-postgres"
  purpose      = "rds-postgres"
  description  = "Allow EKS nodes to reach RDS PostgreSQL on port 5432"
  vpc_id       = module.vpc.vpc_id

  ingress_rules = [
    {
      description     = "PostgreSQL from EKS nodes"
      from_port       = 5432
      to_port         = 5432
      protocol        = "tcp"
      cidr_blocks     = []
      security_groups = [module.eks.node_security_group_id]
    }
  ]

  egress_rules = [
    {
      description = "Allow all outbound"
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      cidr_blocks = ["0.0.0.0/0"]
    }
  ]

  common_tags = var.common_tags
}

###############################################################################
# RDS PostgreSQL
# No shared module exists for standalone RDS yet so these are raw resources.
###############################################################################

resource "aws_db_subnet_group" "postgres" {
  name       = "${local.name_prefix}-postgres"
  subnet_ids = module.vpc.private_subnet_ids

  tags = merge(var.common_tags, {
    Name = "${local.name_prefix}-postgres-subnet-group"
  })
}

resource "random_password" "db" {
  length  = 32
  special = true
  # Characters safe for PostgreSQL connection strings and RDS
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "aws_db_instance" "postgres" {
  identifier = "${local.name_prefix}-postgres"

  engine         = "postgres"
  engine_version = var.postgres_engine_version
  instance_class = var.rds_instance_class

  db_name  = local.db_name
  username = local.db_username
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.postgres.name
  vpc_security_group_ids = [module.rds_sg.security_group_id]

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  multi_az = false

  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  deletion_protection      = false
  skip_final_snapshot      = true
  delete_automated_backups = true

  performance_insights_enabled = true

  tags = merge(var.common_tags, {
    Name = "${local.name_prefix}-postgres"
  })

  lifecycle {
    # random_password.db.result is stable across plans once generated.
    # This guard is a safety net — without it, any change to the random_password
    # resource (e.g. a taint) would also attempt to update RDS in the same plan,
    # which RDS handles as an in-place master password update but avoids surprises.
    ignore_changes = [password]
  }
}

###############################################################################
# Secrets Manager — DB credentials
###############################################################################

module "db_secret" {
  source = "../../../modules/aws-secret-manager"

  # Path matches the ESO ExternalSecret remoteKey in the Helm chart values.yaml
  secret_name        = "dev-intel/database-password"
  secret_description = "RDS PostgreSQL password for dev-intel (innovation-sandbox)"

  # ESO uses property extraction — the secret must be a JSON object with a "password" key
  secret_value = jsonencode({
    password = random_password.db.result
  })

  # Terraform owns this value (generated by random_password) — keep it in sync
  ignore_secret_changes = false

  recovery_window_days = 7

  common_tags = var.common_tags
}

###############################################################################
# ECR Repositories
###############################################################################

# dev-intel ships a single image used by the API Deployment and both CronJobs
module "ecr_dev_intel" {
  source = "../../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  repository_name = "dev-intel"

  scan_on_push                    = true
  enable_default_lifecycle_policy = true
  max_image_count                 = 20


  image_tag_mutability = "IMMUTABLE"
  common_tags          = var.common_tags
}

###############################################################################
# Secrets Manager — Application secrets (placeholder values)
# Operators must update these with real credentials via AWS Console or CLI
# after the initial terraform apply. Terraform will not overwrite them on
# subsequent plans because ignore_secret_changes = true.
###############################################################################

module "github_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "dev-intel/github-token"
  secret_description    = "GitHub API token for dev-intel sync jobs"
  secret_value          = jsonencode({ token = "placeholder" })
  ignore_secret_changes = true
  recovery_window_days  = 7
  common_tags           = var.common_tags
}

module "jira_credentials_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "dev-intel/jira-credentials"
  secret_description = "Jira API credentials for dev-intel sync jobs"
  secret_value = jsonencode({
    "base-url"  = "placeholder"
    email       = "placeholder"
    "api-token" = "placeholder"
  })
  ignore_secret_changes = true
  recovery_window_days  = 7
  common_tags           = var.common_tags
}

module "pagerduty_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "dev-intel/pagerduty-token"
  secret_description    = "PagerDuty API token for dev-intel sync jobs"
  secret_value          = jsonencode({ token = "placeholder" })
  ignore_secret_changes = true
  recovery_window_days  = 7
  common_tags           = var.common_tags
}

###############################################################################
# IRSA — AWS Load Balancer Controller
# Enables the LBC to provision ALBs from Kubernetes Ingress resources.
###############################################################################

data "aws_iam_policy_document" "lbc_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }

    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:kube-system:aws-load-balancer-controller"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "lbc_policy" {
  statement {
    sid    = "AllowELBManagement"
    effect = "Allow"
    actions = [
      "elasticloadbalancing:*",
      "ec2:DescribeAccountAttributes",
      "ec2:DescribeAddresses",
      "ec2:DescribeAvailabilityZones",
      "ec2:DescribeInternetGateways",
      "ec2:DescribeVpcs",
      "ec2:DescribeVpcPeeringConnections",
      "ec2:DescribeSubnets",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeInstances",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeTags",
      "ec2:GetCoipPoolUsage",
      "ec2:DescribeCoipPools",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:RevokeSecurityGroupIngress",
      "ec2:CreateSecurityGroup",
      "ec2:DeleteSecurityGroup",
      "ec2:CreateTags",
      "ec2:DeleteTags",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowCertificateDiscovery"
    effect = "Allow"
    actions = [
      "acm:ListCertificates",
      "acm:DescribeCertificate",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowCognitoForOIDC"
    effect = "Allow"
    actions = [
      "cognito-idp:DescribeUserPoolClient",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowWAFIntegration"
    effect = "Allow"
    actions = [
      "wafv2:GetWebACL",
      "wafv2:GetWebACLForResource",
      "wafv2:AssociateWebACL",
      "wafv2:DisassociateWebACL",
      "waf-regional:GetWebACLForResource",
      "waf-regional:GetWebACL",
      "waf-regional:AssociateWebACL",
      "waf-regional:DisassociateWebACL",
      "shield:GetSubscriptionState",
      "shield:DescribeProtection",
      "shield:CreateProtection",
      "shield:DeleteProtection",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowIAMForServiceLinkedRole"
    effect = "Allow"
    actions = [
      "iam:CreateServiceLinkedRole",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["elasticloadbalancing.amazonaws.com"]
    }
  }
}

module "lbc_irsa_role" {
  source = "../../../modules/iam/role"

  name = "${local.name_prefix}-lbc-irsa"

  assume_role_policy_json = data.aws_iam_policy_document.lbc_assume_role.json

  inline_policies = {
    lbc-policy = data.aws_iam_policy_document.lbc_policy.json
  }

  tags = var.common_tags
}

###############################################################################
# IRSA — External Secrets Operator
# Grants ESO's service account GetSecretValue on all dev-intel/* secrets so
# it can sync them into Kubernetes secrets.
###############################################################################

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "eso_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }

    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:sub"
      # ESO default service account: external-secrets in the external-secrets namespace
      values = ["system:serviceaccount:external-secrets:external-secrets"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "eso_policy" {
  statement {
    sid    = "AllowReadDevIntelSecrets"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret",
    ]
    # Scoped to dev-intel/* prefix only
    resources = [
      "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:dev-intel/*",
    ]
  }
}

module "eso_irsa_role" {
  source = "../../../modules/iam/role"

  name = "${local.name_prefix}-eso-irsa"

  assume_role_policy_json = data.aws_iam_policy_document.eso_assume_role.json

  inline_policies = {
    eso-policy = data.aws_iam_policy_document.eso_policy.json
  }

  tags = var.common_tags
}
