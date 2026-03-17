# ==============================================================================
# REDPANDA PIPELINE - MySQL CDC to S3
# ==============================================================================
# This configuration creates the MySQL CDC pipeline for platformdb-test
# using the shared preprod Redpanda BYOC cluster.

# ------------------------------------------------------------------------------
# IAM USER FOR S3 ACCESS
# ------------------------------------------------------------------------------
# Creates IAM user with access keys for Redpanda Connect S3 access
# (Redpanda Connect cannot use IAM role assumption - requires access keys)

module "redpanda_s3_pipeline_user" {
  source = "../../../modules/iam/user"

  name = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-pipeline"

  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.arn
  }

  secret_path = "redpanda/iam-users"
}

# ------------------------------------------------------------------------------
# IAM POLICY FOR S3 ACCESS
# ------------------------------------------------------------------------------

module "redpanda_s3_access_policy" {
  source = "../../../modules/iam/policy"

  name        = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-access"
  description = "Allow Redpanda ${var.workspace} pipeline to write CDC data to S3"
  path        = "/service-policies/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}"
      },
      {
        Sid    = "ReadWriteObjects"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/${var.redpanda_s3_path_prefix}*"
      },
      {
        Sid    = "CheckpointCache"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/mysql_binlog_position"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

module "redpanda_mysql_to_s3_pipeline" {
  source = "../../../modules/orchestration/redpanda/pipeline"

  display_name    = var.redpanda_pipeline_name
  description     = "PlatformDB MySQL CDC to S3 pipeline (${var.workspace} environment)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3.yaml", {
    mysql_dsn_secret_ref      = "$${secrets.MYSQL_DSN_PLATFORMDB_TEST}"
    mysql_aws_endpoint        = var.mysql_aws_endpoint
    mysql_iam_role_arn        = module.redpanda_platformdb_test_db_role.role_arn
    mysql_tables              = jsonencode(var.mysql_tables)
    aws_key_id_secret_ref     = "$${secrets.AWS_ACCESS_KEY_ID_PLATFORMDB_TEST}"
    aws_secret_key_secret_ref = "$${secrets.AWS_SECRET_ACCESS_KEY_PLATFORMDB_TEST}"
    s3_bucket                 = var.redpanda_s3_bucket
    s3_path_prefix            = var.redpanda_s3_path_prefix
    s3_region                 = var.aws_region
    s3_batching_count         = var.redpanda_s3_batching_count
    s3_batching_period        = var.redpanda_s3_batching_period
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "mysql-platformdb"
    Destination = "s3"
    Pipeline    = "cdc"
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }

  depends_on = [
    module.redpanda_s3_pipeline_user
  ]
}
