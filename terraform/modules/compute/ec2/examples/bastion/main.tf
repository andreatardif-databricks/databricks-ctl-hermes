# ==============================================================================
# EXAMPLE: Simple Bastion Host
# ==============================================================================
# This example shows how to create a simple bastion host with minimal
# configuration - no user data, just SSH and SSM access.

module "bastion" {
  source = "../../../modules/compute/ec2"

  # Required variables
  project_name  = "data"
  environment   = "production"
  instance_name = "bastion"
  vpc_id        = var.vpc_id
  subnet_id     = var.public_subnet_id

  # Instance configuration
  instance_type        = "t3.micro"
  key_name             = var.key_name
  associate_public_ip  = true
  root_volume_size     = 20
  purpose              = "ssh-bastion"

  # No user data needed for bastion

  # Security group configuration - restrict SSH to specific IPs
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = var.allowed_ssh_cidr_blocks
      description = "SSH access from authorized IPs"
    }
  ]

  # IAM configuration
  enable_ssm = true

  # Enhanced security
  disable_api_termination = true

  # Tags
  common_tags = {
    ManagedBy  = "Terraform"
    Team       = "Infrastructure"
    Compliance = "PCI"
  }

  additional_tags = {
    Workload      = "Bastion"
    BackupPolicy  = "Daily"
    CostCenter    = "Infrastructure"
  }
}

# Variables
variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet ID for bastion host"
  type        = string
}

variable "key_name" {
  description = "SSH key pair name"
  type        = string
}

variable "allowed_ssh_cidr_blocks" {
  description = "CIDR blocks allowed to SSH to bastion"
  type        = list(string)
  default     = []  # Must be explicitly provided
}

# Outputs
output "instance_id" {
  value = module.bastion.instance_id
}

output "public_ip" {
  value = module.bastion.instance_public_ip
}

output "ssh_command" {
  value = module.bastion.ssh_connection_command
}

output "ssm_command" {
  value = module.bastion.ssm_session_command
}
