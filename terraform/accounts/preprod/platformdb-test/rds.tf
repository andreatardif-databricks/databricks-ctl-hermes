# ==============================================================================
# AURORA MYSQL PREREQUISITES
# ==============================================================================
# Phase 1: KMS key, security group, subnet group, parameter group
# Phase 2 (separate PR): RDS cluster restored from snapshot
#
# BETWEEN PHASE 1 AND PHASE 2 (manual steps):
#
# 1. Grant preprod decrypt access to the us-staging KMS key:
#    AWS_PROFILE=us-staging aws kms create-grant \
#      --key-id aecb49c8-7b92-469e-9295-cbb4fd6b54ae \
#      --grantee-principal arn:aws:iam::533267194638:root \
#      --operations Decrypt DescribeKey CreateGrant
#
# 2. Share the snapshot with preprod:
#    AWS_PROFILE=us-staging aws rds modify-db-cluster-snapshot-attribute \
#      --db-cluster-snapshot-identifier rds:platform-db-us-east-1-stage-2026-03-11-02-13 \
#      --attribute-name restore \
#      --values-to-add 533267194638
#
# 3. Copy the snapshot in preprod, re-encrypting with the KMS key from this stack's output:
#    AWS_PROFILE=preprod aws rds copy-db-cluster-snapshot \
#      --source-db-cluster-snapshot-identifier arn:aws:rds:us-east-1:092841053073:cluster-snapshot:rds:platform-db-us-east-1-stage-2026-03-11-02-13 \
#      --target-db-cluster-snapshot-identifier platformdb-staging-copy-20260311 \
#      --kms-key-id <rds_kms_key_id from terraform output>
#
# 4. After the copy completes, revoke the KMS grant:
#    AWS_PROFILE=us-staging aws kms revoke-grant \
#      --key-id aecb49c8-7b92-469e-9295-cbb4fd6b54ae \
#      --grant-id <grant-id-from-step-1>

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
# AURORA MYSQL PREREQUISITES (security group, subnet group, parameter group)
# ------------------------------------------------------------------------------

module "aurora_mysql" {
  source = "../../../modules/database/aurora-mysql"

  name_prefix = "${var.project_name}-platformdb-test"
  vpc_id      = module.vpc.vpc_id
  subnet_ids  = module.vpc.private_subnet_ids

  parameter_group_family      = "aurora-mysql8.0"
  parameter_group_suffix      = "cdc"
  parameter_group_description = "Aurora MySQL 8.0 parameter group with binlog enabled for CDC"
  security_group_description  = "Security group for platformdb-test Aurora MySQL"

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

  common_tags = var.common_tags
}
