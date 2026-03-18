# ==============================================================================
# AURORA MYSQL - PLATFORMDB TEST CLUSTER
# ==============================================================================
# Phase 1: KMS key, security group, subnet group, parameter group
# Phase 2: RDS cluster + instance restored from snapshot
#
# The cross-account snapshot copy was done manually (see DATA-1873):
#   Source: rds:platform-db-us-east-1-stage-2026-03-12-02-12 (us-staging 092841053073)
#   Target: platformdb-staging-copy-20260312 (preprod 533267194638)
#   Re-encrypted with KMS key 5e08f177-1d47-4c8a-b78e-af6073317869

# ------------------------------------------------------------------------------
# KMS KEY - For encrypting the restored cluster
# ------------------------------------------------------------------------------

module "rds_kms_key" {
  source = "../../../modules/kms"

  description = "KMS key for platformdb-test Aurora MySQL cluster encryption"
  alias_name  = "${var.project_name}-platformdb-test-rds"

  enable_key_rotation     = true
  deletion_window_in_days = 7

  common_tags = var.common_tags
  purpose_tag = "rds-encryption"
}

# ------------------------------------------------------------------------------
# AURORA MYSQL CLUSTER
# ------------------------------------------------------------------------------

module "aurora_mysql" {
  source = "../../../modules/database/aurora-mysql"

  name_prefix    = "${var.project_name}-platformdb-test"
  vpc_id         = module.vpc.vpc_id
  subnet_ids     = module.vpc.private_subnet_ids
  engine_version = "8.0.mysql_aurora.3.08.2"

  # Restore from the cross-account snapshot copy
  snapshot_identifier = var.snapshot_identifier

  # Encryption - uses the KMS key created above
  storage_encrypted = true
  kms_key_arn       = module.rds_kms_key.key_arn

  # Single serverless v2 instance with Data API
  instance_count = 1
  instance_class = "db.serverless"

  serverlessv2_scaling = {
    min_capacity = 0.5
    max_capacity = 2
  }

  # Data API (HTTP endpoint) - enables SQL queries via AWS API
  enable_http_endpoint = true

  # IAM auth for CDC user (AWSAuthenticationPlugin, no stored passwords)
  iam_database_authentication_enabled = true

  # CDC-optimized parameter group
  parameter_group_family      = "aurora-mysql8.0"
  parameter_group_suffix      = "cdc"
  parameter_group_description = "Aurora MySQL 8.0 parameter group with binlog enabled for CDC"

  cluster_parameters = [
    {
      name         = "binlog_format"
      value        = "ROW"
      apply_method = "pending-reboot"
    },
    {
      name         = "binlog_row_image"
      value        = "FULL"
      apply_method = "pending-reboot"
    },
  ]

  # Security group
  security_group_description = "Security group for platformdb-test Aurora MySQL"

  # Ingress rules are managed by the VPC peering module (redpanda -> 3306)
  # Additional rules can be added here if needed:
  # ingress_rules = [
  #   { description = "MySQL from Redpanda", cidr_blocks = ["10.60.0.0/20"] },
  # ]

  # Temporary test cluster settings
  deletion_protection     = false
  skip_final_snapshot     = true
  backup_retention_period = 1

  common_tags = var.common_tags
}
