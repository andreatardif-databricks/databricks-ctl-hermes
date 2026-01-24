# ==============================================================================
# REDPANDA CONNECT IAM AUTHENTICATION FOR AURORA
# ==============================================================================
# This configuration grants the Redpanda Connect pipeline role permission to
# assume cross-account database roles in preprod for IAM-based Aurora access.
#
# Jira: DATA-1661
# Reference: https://github.com/supahcraig/RPCN-to-Aurora-via-IAM
#
# Architecture:
#   Redpanda Connect (data-sandbox)
#     -> assumes chimera-dev-cross-account-db-* roles (preprod)
#     -> IAM auth to Aurora PostgreSQL (preprod)
#
# Database Users:
#   - redpanda_cdc_rw:  Password auth (existing production pipeline)
#   - redpanda_cdc_iam: IAM auth (testing DATA-1661)
# ==============================================================================

locals {
  # Redpanda cluster ID for CDC pipeline (chimera-dev-db runs on the newer cluster)
  redpanda_cdc_cluster_id = "d4rimigoh6b6hpa1dvig"

  # Preprod account where chimera-dev database lives
  preprod_account_id = "533267194638"

  # Cross-account roles created by terraform-root-modules for database users
  # Each database user with cross_account_principals gets a corresponding IAM role
  redpanda_cross_account_role_arns = [
    "arn:aws:iam::${local.preprod_account_id}:role/chimera-dev-cross-account-db-redpanda_cdc_rw",  # Password auth (production)
    "arn:aws:iam::${local.preprod_account_id}:role/chimera-dev-cross-account-db-redpanda_cdc_iam", # IAM auth (testing)
  ]
}

# ------------------------------------------------------------------------------
# IAM POLICY: Cross-Account Role Assumption for Aurora IAM Auth
# ------------------------------------------------------------------------------
# Grants the Redpanda pipeline permission to assume the cross-account role
# in preprod, which has rds-db:connect permission for the database user.
module "redpanda_aurora_cross_account_policy" {
  source = "../../modules/iam/policy"

  name        = "redpanda-${local.redpanda_cdc_cluster_id}-aurora-cross-account"
  description = "Allow Redpanda Connect to assume cross-account role for Aurora IAM authentication"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AssumeChimeraCrossAccountRole"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = local.redpanda_cross_account_role_arns
      }
    ]
  })

  tags = merge(var.common_tags, {
    Purpose           = "redpanda-aurora-iam-auth"
    RedpandaClusterId = local.redpanda_cdc_cluster_id
    JiraTicket        = "DATA-1661"
  })
}

# ------------------------------------------------------------------------------
# POLICY ATTACHMENT: Attach to Redpanda Pipeline Role
# ------------------------------------------------------------------------------
# The Redpanda Connect pipeline role is created and managed by Redpanda Cloud.
# We attach our cross-account policy to it using the role module with create_role=false.
module "redpanda_connect_pipeline_policy_attachment" {
  source = "../../modules/iam/role"

  create_role        = false
  existing_role_name = "redpanda-${local.redpanda_cdc_cluster_id}-redpanda-connect-pipeline"

  policy_arns = {
    aurora_cross_account = module.redpanda_aurora_cross_account_policy.arn
  }
}
