# ============================================================================== 
# VPC PEERING - Redpanda Broker to ctl-external-contractors
# ============================================================================== 

module "redpanda_broker_to_ctl_external_contractors_peering" {
  source = "../../modules/vpc-peering"

  vpc_id        = "vpc-0f68c1756b53af891"
  vpc_cidr      = "10.1.0.0/16"
  peer_vpc_id   = "vpc-0631ee24c3fd2d14a"
  peer_vpc_cidr = "10.201.0.0/16"
  peer_owner_id = "135624721198" # ctl-databricks account for cross-account peering
  peering_name  = "redpanda-broker-to-ctl-external-contractors"
  auto_accept   = false
  # Note: DNS resolution options must be set manually after peering is accepted
  # for cross-account peering (auto_accept = false)
  requester_allow_remote_dns_resolution = false
  requester_route_table_ids = [
    "rtb-06241cf1c275edc5b",
    "rtb-0d0c6630c752605f0",
    "rtb-0c6424ca9fd144fa6",
    "rtb-0daa038841b0fab42",
    "rtb-0e0357c56f0bca15b",
    "rtb-0a86cbafe087f12bf",
    "rtb-0631a2e7eef742448",
    "rtb-0200ce3c21b44ecdf",
    "rtb-0bf2f6dab4b350d54",
    "rtb-0c002019274b7565b",
    "rtb-0345d9058d9faba28"
  ]
  accepter_route_table_ids = []

  # Security group rules to allow ctl-external-contractors to access Redpanda brokers
  security_group_rules = [
    {
      security_group_id = "sg-03e04e65130ce4477"
      type              = "ingress"
      from_port         = 9092
      to_port           = 9092
      protocol          = "tcp"
      cidr_blocks       = ["10.201.0.0/16"]
      description       = "Allow ctl-external-contractors to Redpanda broker on port 9092"
    },
    {
      security_group_id = "sg-03e04e65130ce4477"
      type              = "ingress"
      from_port         = 8082
      to_port           = 8082
      protocol          = "tcp"
      cidr_blocks       = ["10.201.0.0/16"]
      description       = "Allow ctl-external-contractors to Redpanda broker on port 8082"
    }
  ]

  common_tags = {
    Project     = "redpanda-broker-peering"
    Environment = "data-sandbox"
  }
}

# ==============================================================================
# VPC PEERING - Redpanda Broker to ctl-dev
# ==============================================================================

module "redpanda_broker_to_ctl_dev_peering" {
  source = "../../modules/vpc-peering"

  vpc_id        = "vpc-0f68c1756b53af891"
  vpc_cidr      = "10.1.0.0/16"
  peer_vpc_id   = "vpc-06bb6b96046657081"
  peer_vpc_cidr = "10.171.0.0/16"
  peer_owner_id = "135624721198" # ctl-databricks account for cross-account peering
  peering_name  = "redpanda-broker-to-ctl-dev"
  auto_accept   = false
  requester_route_table_ids = [
    "rtb-06241cf1c275edc5b",
    "rtb-0d0c6630c752605f0",
    "rtb-0c6424ca9fd144fa6",
    "rtb-0daa038841b0fab42",
    "rtb-0e0357c56f0bca15b",
    "rtb-0a86cbafe087f12bf",
    "rtb-0631a2e7eef742448",
    "rtb-0200ce3c21b44ecdf",
    "rtb-0bf2f6dab4b350d54",
    "rtb-0c002019274b7565b",
    "rtb-0345d9058d9faba28"
  ]
  accepter_route_table_ids = []

  # Security group rules to allow ctl-dev to access Redpanda brokers
  security_group_rules = [
    {
      security_group_id = "sg-03e04e65130ce4477"
      type              = "ingress"
      from_port         = 9092
      to_port           = 9092
      protocol          = "tcp"
      cidr_blocks       = ["10.171.0.0/16"]
      description       = "Allow ctl-dev to Redpanda broker on port 9092"
    },
    {
      security_group_id = "sg-03e04e65130ce4477"
      type              = "ingress"
      from_port         = 8082
      to_port           = 8082
      protocol          = "tcp"
      cidr_blocks       = ["10.171.0.0/16"]
      description       = "Allow ctl-dev to Redpanda broker on port 8082"
    }
  ]

  common_tags = {
    Project     = "redpanda-broker-peering"
    Environment = "data-sandbox"
  }
}

# ==============================================================================
# Chimera Cross-Account Database Access Infrastructure
# This configuration sets up the necessary IAM infrastructure for secure
# cross-account access to the Chimera database from the data-sandbox account.
# IAM Module - Cross-account roles and policies for Chimera database access
module "chimera_iam" {
  source = "../../modules/iam/chimera"

  # Chimera Cross-Account Database Access
  chimera_account_id  = var.chimera_account_id
  chimera_environment = var.chimera_environment
  chimera_external_id = var.chimera_external_id

  common_tags = var.common_tags
}

# Database connection module for chimera access
module "chimera_database" {
  source = "../../modules/database"

  chimera_account_id  = var.chimera_account_id
  chimera_environment = var.chimera_environment
  database_name       = var.chimera_database_name
  database_user       = var.chimera_database_user
  region              = var.aws_region
  chimera_external_id = var.chimera_external_id
  common_tags         = var.common_tags
}

# VPC Module for Estuary
module "estuary_vpc" {
  source = "../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment

  # VPC Configuration
  vpc_cidr             = "10.0.0.0/16"
  private_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  public_subnet_cidrs  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

  # Features
  enable_nat_gateway   = true
  enable_vpc_endpoints = true

  # Tagging
  common_tags = var.common_tags
}

# ==============================================================================
# VPC PEERING - Estuary to Default VPC
# ==============================================================================
# VPC Peering connection to enable Estuary data plane access to Aurora PostgreSQL
# in the default VPC (172.31.0.0/16)

module "estuary_to_default_vpc_peering" {
  source = "../../modules/vpc-peering"

  # Estuary VPC (requester)
  vpc_id   = module.estuary_vpc.vpc_id
  vpc_cidr = "10.0.0.0/16"

  # Default VPC (accepter) - where Aurora PostgreSQL lives
  peer_vpc_id   = data.aws_vpc.default.id
  peer_vpc_cidr = data.aws_vpc.default.cidr_block

  peering_name = "estuary-to-default-vpc"
  auto_accept  = true # Both VPCs are in the same account

  # Route table IDs from Estuary VPC (using module outputs)
  # Include both private AND public route tables to ensure all subnets can reach PostgreSQL
  requester_route_table_ids = concat(
    module.estuary_vpc.private_route_table_ids,
    [module.estuary_vpc.public_route_table_id]
  )

  # Route table IDs from Default VPC
  accepter_route_table_ids = data.aws_route_tables.default_vpc.ids

  common_tags = merge(var.common_tags, {
    Purpose = "estuary-aurora-connectivity"
  })

  depends_on = [
    module.estuary_vpc,
    data.aws_route_tables.default_vpc
  ]
}

# ==============================================================================
# EC2 INSTANCE - Chimera Dev Ingest Dry Run
# ==============================================================================
# EC2 instance for testing Chimera database ingest dry run milestone
# Uses the generic ec2 module with Chimera-specific user data template and IAM policy

locals {
  chimera_cross_account_role_arn = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"

  # Render the user data template in this module's context to ensure proper path resolution
  chimera_dry_run_config = templatefile("${path.module}/../../../templates/chimera/db_connect.sh.tpl", {
    project_name              = var.project_name
    environment               = var.environment
    aws_region                = var.aws_region
    chimera_account_id        = var.chimera_account_id
    chimera_environment       = var.chimera_environment
    chimera_db_endpoint       = var.chimera_db_endpoint
    chimera_db_name           = var.chimera_database_name
    chimera_db_user           = var.chimera_database_user
    chimera_external_id       = var.chimera_external_id
    cross_account_role_arn    = local.chimera_cross_account_role_arn
    install_jmeter            = true
    enable_password_auth      = true
    password_auth_secret_name = var.jmeter_chimera_secret_name
    password_auth_db_user     = var.jmeter_chimera_db_user
  })
}

module "chimera_dev_ingest_dry_run" {
  source = "../../modules/compute/ec2"

  # Required
  project_name  = var.project_name
  environment   = var.environment
  instance_name = "chimera-dev-ingest-dry-run"
  vpc_id        = module.estuary_vpc.vpc_id
  subnet_id     = module.estuary_vpc.private_subnet_ids[0]

  # EC2 Configuration
  instance_type    = var.jmeter_instance_type
  key_name         = var.jmeter_key_name
  root_volume_size = 50
  purpose          = "chimera-dev-ingest-dry-run"

  # User data - pre-rendered in local context (plain text, AWS will base64-encode automatically)
  user_data_base64            = local.chimera_dry_run_config
  user_data_replace_on_change = true

  # Security group configuration
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = var.jmeter_allowed_ssh_cidr_blocks
      description = "SSH access"
    }
  ]

  # IAM configuration - custom policy for Chimera cross-account access
  enable_ssm = true
  custom_iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowAssumeChimeraCrossAccountRole"
        Effect   = "Allow"
        Action   = ["sts:AssumeRole"]
        Resource = local.chimera_cross_account_role_arn
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.chimera_external_id
          }
        }
      },
      {
        Sid    = "AllowDescribeRDS"
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBClusters"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowCrossAccountSecretsAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = var.jmeter_chimera_secret_arns
      },
      {
        Sid    = "AllowKMSDecrypt"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = var.jmeter_chimera_kms_key_arns
      },
      {
        Sid    = "AllowS3JMeterArtifacts"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Resource = [
          module.estuary_storage.bucket_arn,
          "${module.estuary_storage.bucket_arn}/jmeter/*"
        ]
      }
    ]
  })
  custom_iam_policy_name = "chimera-cross-account-access"

  common_tags = var.common_tags
}

# ==============================================================================
# TRANSIT GATEWAY - Chimera Database Network Access
# ==============================================================================

# Transit Gateway VPC attachment for connectivity to Chimera resources
# This attaches the data-sandbox VPC to the existing shared Transit Gateway
# managed by the shared-infra account, enabling network connectivity to
# Chimera database resources in the preprod/chimera-dev VPC.
module "chimera_transit_gateway" {
  source = "../../modules/networking/transit_gateway"

  project_name = var.project_name
  environment  = var.environment

  # Existing Transit Gateway (owned by shared-infra account)
  transit_gateway_id = "tgw-0249a7fee2d516c33"

  # Transit Gateway Route Table (managed by shared-infra account)
  # Configure via variable - contact shared-infra team for current route table ID
  # Set to null to skip route table association
  transit_gateway_route_table_id = var.transit_gateway_route_table_id

  # VPC Configuration
  vpc_id          = module.estuary_vpc.vpc_id
  subnet_ids      = module.estuary_vpc.private_subnet_ids
  route_table_ids = module.estuary_vpc.private_route_table_ids

  # Chimera Network CIDRs
  chimera_dev_cidr = "10.23.0.0/16"

  # Only enable dev for now (staging can be added later if needed)
  enable_chimera_stg_route = false

  common_tags = var.common_tags
}

# S3 Storage Module for Estuary data
module "estuary_storage" {
  source = "../../modules/storage"

  bucket_name = "${var.project_name}-${var.environment}-estuary-data"
  common_tags = var.common_tags
}

# OIDC Module for Estuary web identity federation
module "estuary_oidc" {
  source = "../../modules/oidc/estuary"

  estuary_oidc_issuer_url  = var.estuary_oidc_issuer_url
  estuary_oidc_thumbprints = var.estuary_oidc_thumbprints
  common_tags              = var.common_tags
}

# IAM Module for Estuary cross-account access and web identity
module "estuary_iam" {
  source = "../../modules/iam/estuary"

  estuary_account_id  = var.estuary_account_id
  estuary_external_id = var.estuary_external_id
  vpc_arn             = module.estuary_vpc.vpc_arn

  # Web Identity Federation
  oidc_provider_arn              = module.estuary_oidc.provider_arn
  estuary_oidc_condition_key     = var.estuary_oidc_condition_key
  estuary_oidc_subject_condition = var.estuary_oidc_subject_condition
  data_bucket_arn                = module.estuary_storage.bucket_arn

  common_tags = var.common_tags
}

# ==============================================================================
# LAMBDA INFRASTRUCTURE - Chimera CDC Reader
# ==============================================================================

# ECR Repository for Chimera CDC Reader Lambda
module "chimera_cdc_reader_ecr" {
  source = "../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  repository_name = "chimera-cdc-reader"

  # Image scanning and lifecycle
  scan_on_push                    = true
  enable_default_lifecycle_policy = true
  max_image_count                 = 10
  untagged_image_expiration_days  = 7

  common_tags = var.common_tags
}

# Lambda Function - Chimera CDC Reader
module "chimera_cdc_reader_lambda" {
  source = "../../modules/compute/lambda"

  # Ensure ECR repository is created first
  depends_on = [module.chimera_cdc_reader_ecr]

  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  common_tags  = var.common_tags

  # ECR image URI (will be updated by GitHub Actions)
  # NOTE: On first apply, this image may not exist yet.
  # You must push an initial image before creating the Lambda, OR
  # temporarily use a placeholder like "public.ecr.aws/lambda/python:3.12"
  ecr_image_uri = "${module.chimera_cdc_reader_ecr.repository_url}:latest"

  # Lambda configuration
  lambda_timeout     = 300 # 5 minutes
  lambda_memory_size = 512 # MB
  log_retention_days = 30
  log_level          = "INFO"

  # Cross-account access configuration
  cross_account_role_arn = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
  external_id            = var.chimera_external_id

  # Environment variables for database connection
  lambda_environment_variables = {
    CROSS_ACCOUNT_ROLE_ARN = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
    EXTERNAL_ID            = var.chimera_external_id
    DB_ENDPOINT            = var.chimera_db_endpoint
    DB_PORT                = "5432"
    DB_NAME                = var.chimera_database_name
    DB_USER                = var.chimera_database_user
  }

  # Optional: VPC configuration for database access
  # Uncomment when ready to connect to database
  # vpc_config = {
  #   subnet_ids         = module.estuary_vpc.private_subnet_ids
  #   security_group_ids = [module.estuary_vpc.security_group_id]
  # }
}

# ==============================================================================
# EC2 INFRASTRUCTURE - JMeter Load Testing
# ==============================================================================

# EC2 Instance for JMeter load testing against Aurora PostgreSQL
module "jmeter_ec2" {
  source = "../../modules/compute/ec2"

  # Required variables
  project_name  = var.project_name
  environment   = var.environment
  instance_name = "jmeter"
  vpc_id        = var.jmeter_vpc_id
  subnet_id     = var.jmeter_subnet_id

  # Instance Configuration
  instance_type       = var.jmeter_instance_type
  key_name            = var.jmeter_key_name
  associate_public_ip = true
  root_volume_size    = 30
  purpose             = "load-testing"

  # User data - JMeter installation for Aurora testing
  user_data_template_path = "${path.module}/../../modules/compute/ec2/examples/jmeter/user_data_jmeter.sh.tpl"
  user_data_template_vars = {
    project_name = var.project_name
    environment  = var.environment
    rds_endpoint = var.aurora_endpoint
    rds_port     = var.aurora_port
    rds_database = var.aurora_database_name
    rds_username = var.aurora_username
    aws_region   = var.aws_region

    # No Chimera access for this instance
    chimera_db_endpoint = ""
    chimera_db_name     = ""
    chimera_db_user     = ""
    chimera_secret_name = ""
    chimera_account_id  = ""
  }

  # Security group configuration - SSH access
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = var.jmeter_allowed_ssh_cidr_blocks
      description = "SSH access for JMeter instance"
    }
  ]

  # Database access configuration (Aurora in data-sandbox)
  database_config = {
    security_group_id = var.aurora_security_group_id
    port              = var.aurora_port
  }

  # IAM configuration
  enable_ssm = true

  # Tags
  common_tags = var.common_tags

  additional_tags = {
    Workload = "JMeter"
  }
}

# ==============================================================================
# REDPANDA S3 INGESTION INFRASTRUCTURE
# ==============================================================================

# IAM user for Redpanda S3 access
# Access keys are automatically stored in AWS Secrets Manager
module "redpanda_s3_ingest_user" {
  source = "../../modules/iam/user"

  name = "redpanda-s3-ingest"
  path = "/service-accounts/"

  # Inline policy for S3 access
  inline_policies = {
    s3-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Effect = "Allow"
          Action = [
            "s3:PutObject",
            "s3:PutObjectTagging",
            "s3:DeleteObject",
            "s3:GetObject"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  # Secrets configuration
  secret_path                    = "redpanda"
  secret_recovery_window_in_days = 7

  tags = merge(var.common_tags, {
    Name    = "redpanda-s3-ingest"
    Purpose = "redpanda-s3-access"
    Project = "redpanda"
  })
}

# S3 bucket for Redpanda data ingestion with cross-account read access
# for external contractors Databricks workspace
module "redpanda_ingest_bucket" {
  source = "../../modules/storage"

  bucket_name         = "redpanda-ingest-raw"
  enable_versioning   = false # Match DMS pattern
  sse_algorithm       = "AES256"
  block_public_access = true

  # Bucket policy with cross-account read access for external contractors and Unity Catalog
  # Note: Redpanda write access is granted via IAM role inline policy, not bucket policy
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow external contractors instance profile to list bucket (cross-account)
      {
        Sid    = "AllowExternalContractorsListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow external contractors instance profile to read objects (cross-account)
      {
        Sid    = "AllowExternalContractorsReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      },
      # Allow Unity Catalog storage credential role to list bucket (cross-account)
      {
        Sid    = "AllowUnityCatalogListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow Unity Catalog storage credential role to read objects (cross-account)
      {
        Sid    = "AllowUnityCatalogReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      }
    ]
  })

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-data-ingestion"
    Project = "redpanda"
  })

  bucket_tags = {
    Name        = "Redpanda Ingest Raw Bucket"
    Description = "S3 bucket for Redpanda data ingestion from data-sandbox account"
  }
}
