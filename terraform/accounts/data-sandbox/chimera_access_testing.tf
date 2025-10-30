# ==============================================================================
# CHIMERA ACCESS TESTING EC2 INSTANCE
# ==============================================================================
# This file contains infrastructure for testing Chimera database connectivity
# via Transit Gateway. It can be easily removed when testing is complete.
#
# To remove this infrastructure:
# 1. Delete or comment out this entire file
# 2. Run: terraform plan && terraform apply
#
# Created: 2025-10-30
# Purpose: Test connectivity to Chimera DB via TGW
# ==============================================================================

# Data source for Amazon Linux 2 AMI (better SSM support than AL2023)
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# Security Group for Chimera Access Testing EC2
resource "aws_security_group" "chimera_access_test" {
  name        = "${var.project_name}-${var.environment}-chimera-access-test"
  description = "Security group for Chimera access testing EC2 instance"
  vpc_id      = module.estuary_vpc.vpc_id

  # Allow SSH access from within VPC (if needed)
  ingress {
    description = "SSH from VPC"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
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
    Name    = "${var.project_name}-${var.environment}-chimera-access-test"
    Purpose = "chimera-connectivity-testing"
  })
}

# IAM Role for Chimera Access Testing EC2
resource "aws_iam_role" "chimera_access_test" {
  name = "${var.project_name}-${var.environment}-chimera-access-test"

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
    Name    = "${var.project_name}-${var.environment}-chimera-access-test"
    Purpose = "chimera-connectivity-testing"
  })
}

# Attach SSM policy for Session Manager access
resource "aws_iam_role_policy_attachment" "chimera_access_test_ssm" {
  role       = aws_iam_role.chimera_access_test.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Custom IAM policy for Chimera cross-account access
resource "aws_iam_role_policy" "chimera_access_test_custom" {
  name = "${var.project_name}-${var.environment}-chimera-access-test-policy"
  role = aws_iam_role.chimera_access_test.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sts:AssumeRole"
        ]
        Resource = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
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

# IAM Instance Profile
resource "aws_iam_instance_profile" "chimera_access_test" {
  name = "${var.project_name}-${var.environment}-chimera-access-test"
  role = aws_iam_role.chimera_access_test.name

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-chimera-access-test"
  })
}

# User data script for setting up the EC2 instance
locals {
  chimera_access_test_user_data = <<-EOF
    #!/bin/bash
    set -e

    # Update system
    yum update -y

    # Install PostgreSQL 15 client
    amazon-linux-extras install postgresql15 -y

    # Install AWS CLI and boto3 (should already be installed on AL2)
    yum install -y python3 python3-pip
    pip3 install boto3 psycopg2-binary

    # Install network debugging tools
    yum install -y telnet nc tcpdump traceroute bind-utils

    # Create connection helper script
    cat > /home/ec2-user/test-chimera-connection.sh << 'SCRIPT'
    #!/bin/bash

    echo "=============================================="
    echo "Chimera Database Connection Test Script"
    echo "=============================================="
    echo ""

    # Configuration
    CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
    EXTERNAL_ID="${var.chimera_external_id}"
    DB_ENDPOINT="${var.chimera_db_endpoint}"
    DB_PORT="5432"
    DB_NAME="${var.chimera_database_name}"
    DB_USER="${var.chimera_database_user}"
    AWS_REGION="${var.aws_region}"

    echo "Configuration:"
    echo "  DB Endpoint: $DB_ENDPOINT"
    echo "  DB Port: $DB_PORT"
    echo "  DB Name: $DB_NAME"
    echo "  DB User: $DB_USER"
    echo "  Region: $AWS_REGION"
    echo "  Cross-Account Role: $CROSS_ACCOUNT_ROLE_ARN"
    echo ""

    # Test 1: Network connectivity
    echo "Test 1: Testing network connectivity to Chimera DB..."
    if nc -zv $DB_ENDPOINT $DB_PORT 2>&1 | grep -q succeeded; then
        echo "✓ Network connectivity: SUCCESS"
    else
        echo "✗ Network connectivity: FAILED"
        echo "  Troubleshooting:"
        echo "  - Check Transit Gateway attachment"
        echo "  - Verify route tables have 10.23.0.0/16 pointing to TGW"
        echo "  - Check security groups on Chimera DB"
        exit 1
    fi
    echo ""

    # Test 2: DNS resolution
    echo "Test 2: Testing DNS resolution..."
    if dig +short $DB_ENDPOINT | grep -q .; then
        echo "✓ DNS resolution: SUCCESS"
        echo "  IP addresses:"
        dig +short $DB_ENDPOINT | sed 's/^/    /'
    else
        echo "✗ DNS resolution: FAILED"
        exit 1
    fi
    echo ""

    # Test 3: Assume cross-account role
    echo "Test 3: Assuming cross-account role..."
    CREDS=$(aws sts assume-role \
        --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
        --role-session-name "chimera-test-session" \
        --external-id "$EXTERNAL_ID" \
        --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
        --output text 2>&1)

    if [ $? -eq 0 ]; then
        echo "✓ Cross-account role assumption: SUCCESS"
        export AWS_ACCESS_KEY_ID=$(echo $CREDS | awk '{print $1}')
        export AWS_SECRET_ACCESS_KEY=$(echo $CREDS | awk '{print $2}')
        export AWS_SESSION_TOKEN=$(echo $CREDS | awk '{print $3}')
    else
        echo "✗ Cross-account role assumption: FAILED"
        echo "  Error: $CREDS"
        exit 1
    fi
    echo ""

    # Test 4: Get RDS authentication token
    echo "Test 4: Getting RDS authentication token..."
    DB_TOKEN=$(aws rds generate-db-auth-token \
        --hostname $DB_ENDPOINT \
        --port $DB_PORT \
        --username $DB_USER \
        --region $AWS_REGION 2>&1)

    if [ $? -eq 0 ]; then
        echo "✓ RDS auth token generation: SUCCESS"
    else
        echo "✗ RDS auth token generation: FAILED"
        echo "  Error: $DB_TOKEN"
        exit 1
    fi
    echo ""

    # Test 5: Database connection test
    echo "Test 5: Testing database connection..."
    PGPASSWORD="$DB_TOKEN" psql \
        "host=$DB_ENDPOINT port=$DB_PORT dbname=$DB_NAME user=$DB_USER sslmode=require" \
        -c "SELECT version();" 2>&1

    if [ $? -eq 0 ]; then
        echo "✓ Database connection: SUCCESS"
        echo ""
        echo "=============================================="
        echo "All tests passed! You can now connect to the database."
        echo "=============================================="
    else
        echo "✗ Database connection: FAILED"
        echo "  Check database security groups and IAM permissions"
        exit 1
    fi
    SCRIPT

    chmod +x /home/ec2-user/test-chimera-connection.sh
    chown ec2-user:ec2-user /home/ec2-user/test-chimera-connection.sh

    # Create README with instructions
    cat > /home/ec2-user/README.txt << 'README'
    ================================================
    Chimera Database Access Testing Instance
    ================================================

    This EC2 instance is configured to test connectivity to the Chimera database
    via Transit Gateway.

    QUICK START:
    ------------
    1. Run the test script:
       ./test-chimera-connection.sh

    2. If all tests pass, you can connect manually:
       # First, get the RDS auth token (requires assumed role):
       ROLE_ARN="arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.chimera_database_user}"
       EXTERNAL_ID="${var.chimera_external_id}"

       # Assume the role
       CREDS=$(aws sts assume-role \
           --role-arn "$ROLE_ARN" \
           --role-session-name "chimera-session" \
           --external-id "$EXTERNAL_ID" \
           --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
           --output text)

       export AWS_ACCESS_KEY_ID=$(echo $CREDS | awk '{print $1}')
       export AWS_SECRET_ACCESS_KEY=$(echo $CREDS | awk '{print $2}')
       export AWS_SESSION_TOKEN=$(echo $CREDS | awk '{print $3}')

       # Get the token
       TOKEN=$(aws rds generate-db-auth-token \
           --hostname ${var.chimera_db_endpoint} \
           --port 5432 \
           --username ${var.chimera_database_user} \
           --region ${var.aws_region})

       # Connect to database
       PGPASSWORD="$TOKEN" psql \
           "host=${var.chimera_db_endpoint} port=5432 dbname=${var.chimera_database_name} user=${var.chimera_database_user} sslmode=require"

    DATABASE DETAILS:
    -----------------
    Endpoint: ${var.chimera_db_endpoint}
    Port: 5432
    Database: ${var.chimera_database_name}
    User: ${var.chimera_database_user}

    NETWORK DETAILS:
    ----------------
    VPC: Estuary VPC (10.0.0.0/16)
    Subnet: Private subnet (first AZ)
    Transit Gateway: tgw-0249a7fee2d516c33
    Chimera CIDR: 10.23.0.0/16

    TROUBLESHOOTING:
    ----------------
    - Check network connectivity: nc -zv ${var.chimera_db_endpoint} 5432
    - Check DNS resolution: dig ${var.chimera_db_endpoint}
    - Check routes: ip route | grep 10.23
    - Check TGW attachment status in AWS Console
    - Verify security groups allow traffic from 10.0.0.0/16

    README

    chown ec2-user:ec2-user /home/ec2-user/README.txt

    echo "Setup complete! Check /home/ec2-user/README.txt for instructions."
    EOF
}

# EC2 Instance for Chimera Access Testing
resource "aws_instance" "chimera_access_test" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = "t3.small"
  subnet_id              = module.estuary_vpc.private_subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.chimera_access_test.id]
  iam_instance_profile   = aws_iam_instance_profile.chimera_access_test.name
  key_name               = var.jmeter_key_name

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 20
    delete_on_termination = true
    encrypted             = true

    tags = merge(var.common_tags, {
      Name = "${var.project_name}-${var.environment}-chimera-access-test-root"
    })
  }

  user_data = local.chimera_access_test_user_data

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-chimera-access-test"
    Purpose = "chimera-connectivity-testing"
  })

  depends_on = [
    module.chimera_transit_gateway,
    module.estuary_vpc
  ]
}
