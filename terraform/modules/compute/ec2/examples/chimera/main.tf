# ==============================================================================
# EXAMPLE: Chimera Database Testing EC2 Instance
# ==============================================================================
# This example shows how to create an EC2 instance configured for testing
# Chimera database access with cross-account role assumption.

module "chimera_test_ec2" {
  source = "../../../modules/compute/ec2"

  # Required variables
  project_name  = "data"
  environment   = "sandbox"
  instance_name = "chimera-test"
  vpc_id        = var.vpc_id
  subnet_id     = var.private_subnet_id

  # Instance configuration
  instance_type       = "t3.small"
  key_name            = var.key_name
  associate_public_ip = false
  root_volume_size    = 30
  purpose             = "database-testing"

  # User data - Chimera setup
  user_data_template_path = "${path.module}/user_data_chimera.sh"
  user_data_template_vars = {
    chimera_account_id       = var.chimera_account_id
    chimera_environment      = var.chimera_environment
    chimera_db_endpoint      = var.chimera_db_endpoint
    chimera_db_name          = var.chimera_db_name
    chimera_db_user          = var.chimera_db_user
    chimera_external_id      = var.chimera_external_id
    cross_account_role_arn   = var.cross_account_role_arn
    aws_region               = var.aws_region
  }

  # Security group configuration
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/8"]
      description = "SSH access from VPC"
    }
  ]

  # IAM configuration
  enable_ssm = true
  
  # Custom IAM policy for Chimera cross-account access
  custom_iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["sts:AssumeRole"]
        Resource = var.cross_account_role_arn
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.chimera_external_id
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBClusters"
        ]
        Resource = "*"
      }
    ]
  })

  custom_iam_policy_name = "chimera-cross-account-policy"

  # Tags
  common_tags = {
    ManagedBy = "Terraform"
    Team      = "DataEngineering"
  }

  additional_tags = {
    Workload   = "ChimeraDBTesting"
    CostCenter = "DataPlatform"
  }
}

# Variables
variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnet_id" {
  description = "Private subnet ID"
  type        = string
}

variable "key_name" {
  description = "SSH key pair name"
  type        = string
}

variable "chimera_account_id" {
  description = "Chimera AWS account ID"
  type        = string
}

variable "chimera_environment" {
  description = "Chimera environment (dev, stg, prod)"
  type        = string
}

variable "chimera_db_endpoint" {
  description = "Chimera database endpoint"
  type        = string
}

variable "chimera_db_name" {
  description = "Chimera database name"
  type        = string
}

variable "chimera_db_user" {
  description = "Chimera database user"
  type        = string
}

variable "chimera_external_id" {
  description = "External ID for cross-account role assumption"
  type        = string
  sensitive   = true
}

variable "cross_account_role_arn" {
  description = "ARN of the cross-account role to assume"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# Outputs
output "instance_id" {
  value = module.chimera_test_ec2.instance_id
}

output "private_ip" {
  value = module.chimera_test_ec2.instance_private_ip
}

output "ssm_command" {
  value = module.chimera_test_ec2.ssm_session_command
}
