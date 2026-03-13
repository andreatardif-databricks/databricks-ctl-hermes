# ==============================================================================
# REDPANDA → CHIMERA PROD RDS IAM AUTH ROLE
# ==============================================================================
# Allows Redpanda Connect pipeline to assume this role and obtain
# an RDS IAM auth token for the Chimera prod database cluster.
#
# Role is assumed by the Redpanda Connect pipeline service role that runs
# inside the BYOC cluster in this AWS account.

data "aws_rds_cluster" "chimera" {
  cluster_identifier = "shared-chimera-prod-backend"
}

locals {
  redpanda_connect_pipeline_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/redpanda-${local.redpanda_cluster_id}-redpanda-connect-pipeline"
}

module "redpanda_chimera_prod_db_role" {
  source = "../../../modules/iam/role"

  name = "${var.project_name}-${var.environment}-${var.aws_region}-chimera-prod-db-redpanda-cdc-iam"

  assumable_role_arns = [local.redpanda_connect_pipeline_role_arn]

  inline_policies = {
    "rds-iam-connect" = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect   = "Allow"
          Action   = "rds-db:connect"
          Resource = "arn:aws:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${data.aws_rds_cluster.chimera.cluster_resource_id}/redpanda_cdc_iam"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-chimera-prod-db-redpanda-cdc-iam"
    Purpose = "redpanda-cdc-rds-iam-auth"
  })
}
