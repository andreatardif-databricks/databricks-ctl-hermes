# ==============================================================================
# EXAMPLE: JMeter Load Testing EC2 Instance
# ==============================================================================
# This example shows how to create an EC2 instance configured for JMeter
# load testing with PostgreSQL database access.

module "jmeter_ec2" {
  source = "../../../modules/compute/ec2"

  # Required variables
  project_name  = "data"
  environment   = "sandbox"
  instance_name = "jmeter"
  vpc_id        = var.vpc_id
  subnet_id     = var.public_subnet_id

  # Instance configuration
  instance_type        = "t3.medium"
  key_name             = var.key_name
  associate_public_ip  = true
  root_volume_size     = 30
  purpose              = "load-testing"

  # User data - JMeter installation
  user_data_template_path = "${path.module}/user_data_jmeter.sh.tpl"
  user_data_template_vars = {
    project_name = "data"
    environment  = "sandbox"
    rds_endpoint = var.rds_endpoint
    rds_port     = var.rds_port
    rds_database = var.rds_database_name
    rds_username = var.rds_username
    aws_region   = var.aws_region
  }

  # Security group configuration
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/8"]  # Restrict to corporate network
      description = "SSH access from corporate network"
    }
  ]

  # Database access configuration
  database_config = {
    security_group_id = var.rds_security_group_id
    port              = 5432
  }

  # IAM configuration
  enable_ssm = true

  # Tags
  common_tags = {
    ManagedBy = "Terraform"
    Team      = "DataEngineering"
  }

  additional_tags = {
    Workload = "JMeter"
    CostCenter = "DataPlatform"
  }
}

# Variables
variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet ID"
  type        = string
}

variable "key_name" {
  description = "SSH key pair name"
  type        = string
}

variable "rds_security_group_id" {
  description = "RDS security group ID"
  type        = string
}

variable "rds_endpoint" {
  description = "RDS endpoint"
  type        = string
}

variable "rds_port" {
  description = "RDS port"
  type        = number
  default     = 5432
}

variable "rds_database_name" {
  description = "RDS database name"
  type        = string
}

variable "rds_username" {
  description = "RDS username"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# Outputs
output "instance_id" {
  value = module.jmeter_ec2.instance_id
}

output "public_ip" {
  value = module.jmeter_ec2.instance_public_ip
}

output "ssh_command" {
  value = module.jmeter_ec2.ssh_connection_command
}

output "ssm_command" {
  value = module.jmeter_ec2.ssm_session_command
}
