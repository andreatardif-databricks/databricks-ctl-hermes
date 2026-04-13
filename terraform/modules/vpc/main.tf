# terraform/modules/vpc/main.tf

# ==============================================================================
# LOCALS - Determine if using existing VPC or creating new resources
# ==============================================================================
locals {
  # Use existing VPC ID if provided, otherwise use newly created VPC
  vpc_id = var.use_existing_vpc ? var.existing_vpc_id : aws_vpc.main[0].id

  # Use existing subnets if provided, otherwise use newly created subnets
  private_subnet_ids = var.use_existing_vpc ? var.existing_subnet_ids : aws_subnet.private[*].id

  # Use existing route tables if provided, otherwise use newly created route tables
  route_table_ids = var.use_existing_vpc ? var.existing_route_table_ids : concat([aws_route_table.public[0].id], aws_route_table.private[*].id)

  # Use existing security groups if provided, otherwise use newly created security group
  vpc_endpoint_security_group_ids = var.use_existing_vpc ? var.existing_security_group_ids : [aws_security_group.vpc_endpoints[0].id]
}

# ==============================================================================
# VPC RESOURCES (only created when use_existing_vpc = false)
# ==============================================================================

# VPC
resource "aws_vpc" "main" {
  count = var.use_existing_vpc ? 0 : 1

  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-vpc"
  })
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  count = var.use_existing_vpc ? 0 : 1

  vpc_id = aws_vpc.main[0].id

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-igw"
  })
}

# Private Subnets (for Estuary resources)
resource "aws_subnet" "private" {
  count = var.use_existing_vpc ? 0 : length(var.private_subnet_cidrs)

  vpc_id            = aws_vpc.main[0].id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-private-subnet-${count.index + 1}"
    Type = "private"
  })
}

# Public Subnets (for NAT Gateways)
resource "aws_subnet" "public" {
  count = var.use_existing_vpc ? 0 : length(var.public_subnet_cidrs)

  vpc_id                  = aws_vpc.main[0].id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = merge(var.common_tags, var.public_subnet_tags, {
    Name = "${var.project_name}-${var.environment}-public-subnet-${count.index + 1}"
    Type = "public"
  })
}

# Elastic IPs for NAT Gateways
resource "aws_eip" "nat" {
  count = var.use_existing_vpc ? 0 : (var.enable_nat_gateway ? (var.single_nat_gateway ? 1 : length(var.public_subnet_cidrs)) : 0)

  domain     = "vpc"
  depends_on = [aws_internet_gateway.main]

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-nat-eip-${count.index + 1}"
  })
}

# NAT Gateways
resource "aws_nat_gateway" "main" {
  count = var.use_existing_vpc ? 0 : (var.enable_nat_gateway ? (var.single_nat_gateway ? 1 : length(var.public_subnet_cidrs)) : 0)

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-nat-gateway-${count.index + 1}"
  })

  depends_on = [aws_internet_gateway.main]
}

# Route Table for Public Subnets
resource "aws_route_table" "public" {
  count = var.use_existing_vpc ? 0 : 1

  vpc_id = aws_vpc.main[0].id

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-public-rt"
  })

  lifecycle {
    ignore_changes = [route]
  }
}

# Separate route resource for Internet Gateway (allows other modules to add routes)
resource "aws_route" "public_internet_gateway" {
  count = var.use_existing_vpc ? 0 : 1

  route_table_id         = aws_route_table.public[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main[0].id
}

# Route Table for Private Subnets
resource "aws_route_table" "private" {
  count = var.use_existing_vpc ? 0 : length(var.private_subnet_cidrs)

  vpc_id = aws_vpc.main[0].id

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-private-rt-${count.index + 1}"
  })

  lifecycle {
    ignore_changes = [route]
  }
}

# Separate route resource for NAT Gateway (allows other modules to add routes)
resource "aws_route" "private_nat_gateway" {
  count = var.use_existing_vpc ? 0 : (var.enable_nat_gateway ? length(var.private_subnet_cidrs) : 0)

  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = var.single_nat_gateway ? aws_nat_gateway.main[0].id : aws_nat_gateway.main[count.index].id
}

# Associate Public Subnets with Public Route Table
resource "aws_route_table_association" "public" {
  count = var.use_existing_vpc ? 0 : length(var.public_subnet_cidrs)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public[0].id
}

# Associate Private Subnets with Private Route Tables
resource "aws_route_table_association" "private" {
  count = var.use_existing_vpc ? 0 : length(var.private_subnet_cidrs)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# Security Group for Estuary Resources
resource "aws_security_group" "estuary" {
  count = var.use_existing_vpc ? 0 : (var.create_estuary_security_group ? 1 : 0)

  name_prefix = "${var.project_name}-${var.environment}-estuary-"
  vpc_id      = aws_vpc.main[0].id
  description = "Security group for Estuary resources"

  # Inbound rules
  ingress {
    description = "HTTPS from VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main[0].cidr_block]
  }

  ingress {
    description = "HTTP from VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main[0].cidr_block]
  }

  # Custom ports that Estuary might need
  dynamic "ingress" {
    for_each = var.estuary_custom_ports
    content {
      description = ingress.value.description
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = [aws_vpc.main[0].cidr_block]
    }
  }

  # Outbound rules
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-estuary-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# ==============================================================================
# VPC ENDPOINTS (created for both new and existing VPCs)
# ==============================================================================

# VPC Endpoint for S3 (Gateway endpoint - requires route tables)
resource "aws_vpc_endpoint" "s3" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "s3", true) && length(local.route_table_ids) > 0) ? 1 : 0

  vpc_id       = local.vpc_id
  service_name = "com.amazonaws.${data.aws_region.current.name}.s3"

  route_table_ids = local.route_table_ids

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-s3-endpoint"
  })
}

# VPC Endpoint for EC2 (if needed)
resource "aws_vpc_endpoint" "ec2" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "ec2", true)) ? 1 : 0

  vpc_id             = local.vpc_id
  service_name       = "com.amazonaws.${data.aws_region.current.name}.ec2"
  vpc_endpoint_type  = "Interface"
  subnet_ids         = local.private_subnet_ids
  security_group_ids = local.vpc_endpoint_security_group_ids

  private_dns_enabled = var.enable_private_dns

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-ec2-endpoint"
  })
}

# VPC Endpoint for SSM (required for Session Manager)
resource "aws_vpc_endpoint" "ssm" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "ssm", true)) ? 1 : 0

  vpc_id             = local.vpc_id
  service_name       = "com.amazonaws.${data.aws_region.current.name}.ssm"
  vpc_endpoint_type  = "Interface"
  subnet_ids         = local.private_subnet_ids
  security_group_ids = local.vpc_endpoint_security_group_ids

  private_dns_enabled = var.enable_private_dns

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-ssm-endpoint"
  })
}

# VPC Endpoint for SSM Messages (required for Session Manager)
resource "aws_vpc_endpoint" "ssmmessages" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "ssmmessages", true)) ? 1 : 0

  vpc_id             = local.vpc_id
  service_name       = "com.amazonaws.${data.aws_region.current.name}.ssmmessages"
  vpc_endpoint_type  = "Interface"
  subnet_ids         = local.private_subnet_ids
  security_group_ids = local.vpc_endpoint_security_group_ids

  private_dns_enabled = var.enable_private_dns

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-ssmmessages-endpoint"
  })
}

# VPC Endpoint for EC2 Messages (required for Session Manager)
resource "aws_vpc_endpoint" "ec2messages" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "ec2messages", true)) ? 1 : 0

  vpc_id             = local.vpc_id
  service_name       = "com.amazonaws.${data.aws_region.current.name}.ec2messages"
  vpc_endpoint_type  = "Interface"
  subnet_ids         = local.private_subnet_ids
  security_group_ids = local.vpc_endpoint_security_group_ids

  private_dns_enabled = var.enable_private_dns

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-ec2messages-endpoint"
  })
}

# VPC Endpoint for STS (required for Databricks and cross-account operations)
resource "aws_vpc_endpoint" "sts" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "sts", true)) ? 1 : 0

  vpc_id             = local.vpc_id
  service_name       = "com.amazonaws.${data.aws_region.current.name}.sts"
  vpc_endpoint_type  = "Interface"
  subnet_ids         = local.private_subnet_ids
  security_group_ids = local.vpc_endpoint_security_group_ids

  private_dns_enabled = var.enable_private_dns

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-sts-endpoint"
  })
}

# VPC Endpoint for Secrets Manager (required for Databricks secrets)
resource "aws_vpc_endpoint" "secretsmanager" {
  count = (var.enable_vpc_endpoints && lookup(var.vpc_endpoints, "secretsmanager", true)) ? 1 : 0

  vpc_id             = local.vpc_id
  service_name       = "com.amazonaws.${data.aws_region.current.name}.secretsmanager"
  vpc_endpoint_type  = "Interface"
  subnet_ids         = local.private_subnet_ids
  security_group_ids = local.vpc_endpoint_security_group_ids

  private_dns_enabled = var.enable_private_dns

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-secretsmanager-endpoint"
  })
}

# Security Group for VPC Endpoints
resource "aws_security_group" "vpc_endpoints" {
  count = (var.enable_vpc_endpoints && !var.use_existing_vpc) ? 1 : 0

  name_prefix = "${var.project_name}-${var.environment}-vpc-endpoints-"
  vpc_id      = aws_vpc.main[0].id
  description = "Security group for VPC endpoints"

  ingress {
    description = "HTTPS from VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main[0].cidr_block]
  }

  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-vpc-endpoints-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}
