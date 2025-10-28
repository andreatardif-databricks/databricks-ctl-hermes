# ==============================================================================
# EC2 INSTANCE - JMeter Load Testing
# ==============================================================================
# This module creates an EC2 instance for running JMeter load tests against
# Aurora PostgreSQL database

# Data source for latest Amazon Linux 2023 AMI
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Security group for EC2 instance
resource "aws_security_group" "jmeter_ec2" {
  name        = "${var.project_name}-${var.environment}-jmeter-ec2"
  description = "Security group for JMeter EC2 instance"
  vpc_id      = var.vpc_id

  # Allow SSH access from anywhere (consider restricting this to your IP)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidr_blocks
    description = "SSH access"
  }

  # Allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-jmeter-ec2"
    Purpose = "jmeter-load-testing"
  })
}

# Allow EC2 to connect to RDS security group
resource "aws_security_group_rule" "rds_allow_ec2" {
  count                    = var.rds_security_group_id != "" ? 1 : 0
  type                     = "ingress"
  from_port                = var.rds_port
  to_port                  = var.rds_port
  protocol                 = "tcp"
  security_group_id        = var.rds_security_group_id
  source_security_group_id = aws_security_group.jmeter_ec2.id
  description              = "Allow JMeter EC2 to connect to Aurora RDS"
}

# IAM role for EC2 instance
resource "aws_iam_role" "jmeter_ec2" {
  name = "${var.project_name}-${var.environment}-jmeter-ec2"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-jmeter-ec2"
    Purpose = "ec2-instance-role"
  })
}

# Attach SSM policy for Session Manager access
resource "aws_iam_role_policy_attachment" "jmeter_ec2_ssm" {
  role       = aws_iam_role.jmeter_ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# IAM instance profile
resource "aws_iam_instance_profile" "jmeter_ec2" {
  name = "${var.project_name}-${var.environment}-jmeter-ec2"
  role = aws_iam_role.jmeter_ec2.name

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-jmeter-ec2"
    Purpose = "ec2-instance-profile"
  })
}

# User data script to install JMeter and dependencies
locals {
  user_data = templatefile("${path.module}/templates/user_data.sh.tpl", {
    project_name    = var.project_name
    environment     = var.environment
    rds_endpoint    = var.rds_endpoint
    rds_port        = var.rds_port
    rds_database    = var.rds_database_name
    rds_username    = var.rds_username
    aws_region      = var.aws_region
  })
}

# EC2 instance
resource "aws_instance" "jmeter" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.jmeter_ec2.id]
  iam_instance_profile   = aws_iam_instance_profile.jmeter_ec2.name

  # User data to install JMeter
  user_data = local.user_data

  # Enable detailed monitoring
  monitoring = true

  # Root volume configuration
  root_block_device {
    volume_size           = var.root_volume_size
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true

    tags = merge(var.common_tags, {
      Name    = "${var.project_name}-${var.environment}-jmeter-ec2-root"
      Purpose = "jmeter-root-volume"
    })
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-jmeter-ec2"
    Purpose = "jmeter-load-testing"
  })

  lifecycle {
    ignore_changes = [
      ami,
      user_data
    ]
  }
}
