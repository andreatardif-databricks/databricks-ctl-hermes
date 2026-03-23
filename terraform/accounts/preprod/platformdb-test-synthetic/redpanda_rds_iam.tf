# ==============================================================================
# REDPANDA → PLATFORMDB TEST RDS IAM AUTH ROLE (SYNTHETIC DATA)
# ==============================================================================
# Allows Redpanda Connect pipeline to assume this role and obtain
# an RDS IAM auth token to write synthetic data into the platformdb-test cluster.
#
# Role is assumed by the Redpanda Connect pipeline service role that runs
# inside the BYOC cluster in this AWS account.

module "redpanda_platformdb_test_synthetic_db_role" {
  source = "../../../modules/iam/role"

  name = "${var.project_name}-${var.environment}-${var.aws_region}-platformdb-test-synthetic-redpanda-iam"

  assumable_role_arns = [local.redpanda_connect_pipeline_role_arn]

  inline_policies = {
    "rds-iam-connect" = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect   = "Allow"
          Action   = "rds-db:connect"
          Resource = "arn:aws:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${data.aws_rds_cluster.platformdb_test.cluster_resource_id}/redpanda_synthetic"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-platformdb-test-synthetic-redpanda-iam"
    Purpose = "redpanda-synthetic-rds-iam-auth"
  })
}
