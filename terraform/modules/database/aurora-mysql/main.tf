# ==============================================================================
# AURORA MYSQL MODULE
# ==============================================================================
# Complete Aurora MySQL cluster module including:
# - Security group
# - DB subnet group
# - Cluster parameter group
# - RDS cluster (optional snapshot restore)
# - RDS cluster instances (writer + optional readers)
#
# Usage:
#   module "platformdb" {
#     source = "../../../modules/database/aurora-mysql"
#
#     name_prefix    = "hermes-platformdb-test"
#     vpc_id         = module.vpc.vpc_id
#     subnet_ids     = module.vpc.private_subnet_ids
#     engine_version = "8.0.mysql_aurora.3.08.2"
#     instance_class = "db.t4g.medium"
#     instance_count = 1
#
#     snapshot_identifier = "my-snapshot"  # or null for empty cluster
#     kms_key_arn         = module.kms.key_arn
#
#     cluster_parameters = [
#       { name = "binlog_format", value = "ROW", apply_method = "pending-reboot" },
#     ]
#
#     ingress_rules = [
#       { description = "MySQL from app", cidr_blocks = ["10.0.0.0/16"] },
#     ]
#   }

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

resource "aws_security_group_rule" "ingress" {
  count = length(var.ingress_rules)

  type              = "ingress"
  security_group_id = aws_security_group.this.id
  description       = var.ingress_rules[count.index].description
  from_port         = var.ingress_rules[count.index].from_port
  to_port           = var.ingress_rules[count.index].to_port
  protocol          = var.ingress_rules[count.index].protocol

  # Use cidr_blocks or source security group, not both
  cidr_blocks = length(var.ingress_rules[count.index].cidr_blocks) > 0 ? var.ingress_rules[count.index].cidr_blocks : null

  source_security_group_id = (
    length(var.ingress_rules[count.index].security_groups) > 0
    ? var.ingress_rules[count.index].security_groups[0]
    : null
  )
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

# ------------------------------------------------------------------------------
# AURORA MYSQL CLUSTER
# ------------------------------------------------------------------------------

resource "aws_rds_cluster" "this" {
  cluster_identifier = var.name_prefix
  engine             = "aurora-mysql"
  engine_version     = var.engine_version

  # Snapshot restore (null = create empty cluster)
  snapshot_identifier = var.snapshot_identifier

  # Only used when creating a fresh cluster (ignored on snapshot restore)
  database_name   = var.snapshot_identifier == null ? var.database_name : null
  master_username = var.snapshot_identifier == null ? var.master_username : null
  master_password = var.snapshot_identifier == null ? var.master_password : null

  # Network
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]

  # Encryption
  storage_encrypted = var.storage_encrypted
  kms_key_id        = var.kms_key_arn

  # Parameter group
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.this.name

  # Backup & maintenance
  backup_retention_period      = var.backup_retention_period
  preferred_backup_window      = var.preferred_backup_window
  preferred_maintenance_window = var.preferred_maintenance_window

  # Deletion
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.final_snapshot_identifier

  apply_immediately                   = var.apply_immediately
  enable_http_endpoint                = var.enable_http_endpoint
  iam_database_authentication_enabled = var.iam_database_authentication_enabled

  dynamic "serverlessv2_scaling_configuration" {
    for_each = var.serverlessv2_scaling != null ? [var.serverlessv2_scaling] : []
    content {
      min_capacity = serverlessv2_scaling_configuration.value.min_capacity
      max_capacity = serverlessv2_scaling_configuration.value.max_capacity
    }
  }

  tags = merge(var.common_tags, {
    Name = var.name_prefix
  })

  lifecycle {
    # After initial restore, snapshot_identifier and engine_version should not
    # trigger a replacement on subsequent applies
    ignore_changes = [
      snapshot_identifier,
      engine_version,
    ]
  }
}

# ------------------------------------------------------------------------------
# AURORA MYSQL INSTANCES
# ------------------------------------------------------------------------------

resource "aws_rds_cluster_instance" "this" {
  count = var.instance_count

  identifier         = "${var.name_prefix}-${count.index == 0 ? "writer" : "reader-${count.index}"}"
  cluster_identifier = aws_rds_cluster.this.id
  engine             = aws_rds_cluster.this.engine
  engine_version     = aws_rds_cluster.this.engine_version
  instance_class     = var.instance_class

  publicly_accessible          = var.publicly_accessible
  performance_insights_enabled = var.performance_insights_enabled
  auto_minor_version_upgrade   = var.auto_minor_version_upgrade
  apply_immediately            = var.apply_immediately

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-${count.index == 0 ? "writer" : "reader-${count.index}"}"
  })
}
