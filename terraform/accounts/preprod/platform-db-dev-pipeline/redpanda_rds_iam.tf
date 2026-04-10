# ==============================================================================
# REDPANDA → PLATFORM DB DEV RDS IAM AUTH CROSS-ACCOUNT ACCESS
# ==============================================================================
# The platform-db-dev cluster lives in us-staging (092841053073) while the
# Redpanda BYOC cluster runs in preprod (533267194638). Cross-account role
# assumption requires an explicit sts:AssumeRole Allow on the calling role —
# unlike same-account assumption (e.g. platformdb-test) where the target
# role's trust policy alone is sufficient.
#
# This grants the Redpanda Connect pipeline role in preprod permission to
# assume the cross-account IAM role created in us-staging/shared-infrastructure
# that generates RDS IAM auth tokens for the platform-db-dev cluster.

locals {
  redpanda_connect_pipeline_role_name = "redpanda-${local.redpanda_cluster_id}-redpanda-connect-pipeline"
}

module "redpanda_platform_db_dev_cross_account_policy" {
  source = "../../../modules/iam/role"

  create_role        = false
  existing_role_name = local.redpanda_connect_pipeline_role_name

  inline_policies = {
    "assume-platform-db-dev-cdc-iam-role" = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid      = "AllowCrossAccountRDSIAMRoleAssumption"
          Effect   = "Allow"
          Action   = "sts:AssumeRole"
          Resource = var.mysql_iam_role_arn
        }
      ]
    })
  }
}
