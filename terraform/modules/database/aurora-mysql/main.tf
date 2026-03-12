# ==============================================================================
# AURORA MYSQL PREREQUISITES
# ==============================================================================
# Reusable module for Aurora MySQL cluster prerequisites:
# - Security group (MySQL 3306, outbound all)
# - DB subnet group
# - Cluster parameter group (optional CDC binlog settings)

# ------------------------------------------------------------------------------
# SECURITY GROUP
# ------------------------------------------------------------------------------

resource "aws_security_group" "this" {
  name_prefix = "${var.name_prefix}-mysql-"
  vpc_id      = var.vpc_id
  description = var.security_group_description

  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-mysql-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# ------------------------------------------------------------------------------
# DB SUBNET GROUP
# ------------------------------------------------------------------------------

resource "aws_db_subnet_group" "this" {
  name       = var.name_prefix
  subnet_ids = var.subnet_ids

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-db-subnet-group"
  })
}

# ------------------------------------------------------------------------------
# CLUSTER PARAMETER GROUP
# ------------------------------------------------------------------------------

resource "aws_rds_cluster_parameter_group" "this" {
  family      = var.parameter_group_family
  name        = "${var.name_prefix}-${var.parameter_group_suffix}"
  description = var.parameter_group_description

  dynamic "parameter" {
    for_each = var.cluster_parameters
    content {
      name         = parameter.value.name
      value        = parameter.value.value
      apply_method = lookup(parameter.value, "apply_method", "pending-reboot")
    }
  }

  tags = var.common_tags
}
