# ==============================================================================
# INGESTION INSTANCE PROFILES
# ==============================================================================
# Instance profiles for Databricks classic compute pipelines.
# Managed policies are defined once and can be shared across multiple profiles
# as new data sources are added.

locals {
  ingestion_instance_profile_name = "${var.project}-${var.redpanda_s3_environment}-${var.workspace_name}-ingestion-instance-profile"
  redpanda_dev_bucket_name        = "${var.project}-${var.redpanda_s3_environment}-${var.aws_region}-${var.workspace_name}-redpanda-ingest-raw"
}

# ==============================================================================
# MANAGED POLICIES
# ==============================================================================

module "redpanda_preprod_read_policy" {
  source = "../../../modules/iam/policy"

  name        = "${var.project}-${var.redpanda_s3_environment}-${var.workspace_name}-redpanda-s3-read"
  description = "Read access to ${local.redpanda_dev_bucket_name} in the ${var.redpanda_s3_environment} account"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ListBucket"
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = "arn:aws:s3:::${local.redpanda_dev_bucket_name}"
      },
      {
        Sid      = "ReadObjects"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "arn:aws:s3:::${local.redpanda_dev_bucket_name}/*"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project}-${var.redpanda_s3_environment}-${var.workspace_name}-redpanda-s3-read"
    Purpose = "cross-account-s3-read"
  })
}

# ==============================================================================
# IAM ROLE
# ==============================================================================

module "redpanda_iam_role" {
  source = "../../../modules/iam/role"

  name             = local.ingestion_instance_profile_name
  instance_profile = true

  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  policy_arns = {
    redpanda-read = module.redpanda_preprod_read_policy.arn
  }

  tags = merge(var.common_tags, {
    Name    = local.ingestion_instance_profile_name
    Purpose = "databricks-classic-compute-s3-ingestion"
  })
}

# ==============================================================================
# DATABRICKS REGISTRATION
# ==============================================================================

module "redpanda_instance_profile" {
  source = "../../../modules/databricks/instance-profile"

  instance_profile_arn = module.redpanda_iam_role.instance_profile_arn
}

# ==============================================================================
# INSTANCE PROFILE ACCESS
# ==============================================================================

module "data_eng_redpanda_instance_profile" {
  source = "../../../modules/databricks/group-instance-profile"

  group_id            = data.databricks_group.data_eng.id
  instance_profile_id = module.redpanda_instance_profile.instance_profile_arn
}

module "github_actions_redpanda_role" {
  source = "../../../modules/databricks/service-principal-role"

  service_principal_id = module.github_actions_service_principal.service_principal_id
  role                 = module.redpanda_instance_profile.instance_profile_arn
}

module "run_as_sp_redpanda_role" {
  source = "../../../modules/databricks/service-principal-role"

  service_principal_id = data.databricks_service_principal.run_as_sp.id
  role                 = module.redpanda_instance_profile.instance_profile_arn
}
