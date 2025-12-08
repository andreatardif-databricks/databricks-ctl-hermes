# ==============================================================================
# EC2 INSTANCE FOR CHIMERA DATABASE ACCESS TESTING
# ==============================================================================
# This EC2 instance is used for interactive debugging of Chimera database access
# It includes PostgreSQL client, AWS CLI, and network debugging tools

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

# Security Group for EC2 Instance
resource "aws_security_group" "chimera_test_ec2" {
  name        = "${var.project_name}-${var.environment}-chimera-test-ec2"
  description = "Security group for Chimera database testing EC2 instance"
  vpc_id      = var.vpc_id

  # Allow SSH inbound from specified CIDR blocks
  ingress {
    description = "SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidr_blocks
  }

  # Allow all outbound traffic
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-chimera-test-ec2"
    Purpose = "chimera-database-testing"
  })
}

# IAM Role for EC2 Instance
resource "aws_iam_role" "chimera_test_ec2" {
  name = "${var.project_name}-${var.environment}-chimera-test-ec2"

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
    Name    = "${var.project_name}-${var.environment}-chimera-test-ec2"
    Purpose = "chimera-database-testing"
  })
}

# Attach SSM policy for Session Manager access (backup access method)
resource "aws_iam_role_policy_attachment" "chimera_test_ec2_ssm" {
  role       = aws_iam_role.chimera_test_ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Custom IAM policy for Chimera cross-account access
resource "aws_iam_role_policy" "chimera_test_ec2_custom" {
  name = "${var.project_name}-${var.environment}-chimera-test-ec2-policy"
  role = aws_iam_role.chimera_test_ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sts:AssumeRole"
        ]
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
}

# Optional IAM policy for Secrets Manager cross-account access (password-auth users)
resource "aws_iam_role_policy" "secrets_access" {
  count = length(var.secrets_manager_secret_arns) > 0 ? 1 : 0

  name = "${var.project_name}-${var.environment}-chimera-test-ec2-secrets"
  role = aws_iam_role.chimera_test_ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCrossAccountSecretsAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = var.secrets_manager_secret_arns
      },
      {
        Sid    = "AllowKMSDecrypt"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = var.secrets_manager_kms_key_arns
      }
    ]
  })
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "chimera_test_ec2" {
  name = "${var.project_name}-${var.environment}-chimera-test-ec2"
  role = aws_iam_role.chimera_test_ec2.name

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-chimera-test-ec2"
  })
}

# EC2 Instance
resource "aws_instance" "chimera_test" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.chimera_test_ec2.id]
  iam_instance_profile   = aws_iam_instance_profile.chimera_test_ec2.name
  key_name               = var.key_name

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    delete_on_termination = true
    encrypted             = true

    tags = merge(var.common_tags, {
      Name = "${var.project_name}-${var.environment}-chimera-test-ec2-root"
    })
  }

  user_data = templatefile("${path.module}/user_data.sh", {
    chimera_account_id     = var.chimera_account_id
    chimera_environment    = var.chimera_environment
    chimera_db_endpoint    = var.chimera_db_endpoint
    chimera_db_name        = var.chimera_db_name
    chimera_db_user        = var.chimera_db_user
    chimera_external_id    = var.chimera_external_id
    cross_account_role_arn = var.cross_account_role_arn
    aws_region             = var.aws_region
    # Password auth configuration
    enable_password_auth      = var.enable_password_auth
    password_auth_secret_name = var.password_auth_secret_name
    password_auth_db_user     = var.password_auth_db_user
    # JMeter installation
    install_jmeter = var.install_jmeter
  })

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-chimera-test-ec2"
    Purpose = "chimera-database-testing"
  })
}
