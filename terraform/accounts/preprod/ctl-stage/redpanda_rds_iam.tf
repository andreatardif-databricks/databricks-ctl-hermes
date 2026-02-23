# ==============================================================================
# REDPANDA → CHIMERA STAGE RDS IAM AUTH ROLE
# ==============================================================================
# Allows Redpanda Connect pipeline to assume this role and obtain
# an RDS IAM auth token for the Chimera stage database cluster.
#
# Role is assumed by the Redpanda Connect pipeline service role that runs
# inside the BYOC cluster in this AWS account.

data "aws_rds_cluster" "chimera" {
  cluster_identifier = "shared-chimera-stg-backend"
}

locals {
  redpanda_connect_pipeline_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/redpanda-${local.redpanda_cluster_id}-redpanda-connect-pipeline"
}

resource "aws_iam_role" "redpanda_chimera_stg_db" {
  name        = "${var.project_name}-${var.environment}-${var.aws_region}-chimera-stg-db-redpanda-cdc-iam"
  description = "Allows Redpanda Connect CDC pipeline to authenticate to Chimera stage RDS via IAM"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { AWS = local.redpanda_connect_pipeline_role_arn }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-chimera-stg-db-redpanda-cdc-iam"
    Purpose = "redpanda-cdc-rds-iam-auth"
  })
}

resource "aws_iam_role_policy" "redpanda_chimera_stg_db_connect" {
  name = "rds-iam-connect"
  role = aws_iam_role.redpanda_chimera_stg_db.id

  policy = jsonencode({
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
