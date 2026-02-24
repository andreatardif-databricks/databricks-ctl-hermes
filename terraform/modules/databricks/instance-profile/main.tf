/**
 * # Databricks Instance Profile Module
 *
 * Creates an IAM role + instance profile for Databricks classic compute
 * and registers it with Databricks so it can be selected in cluster/pipeline
 * configurations under Admin Settings > Instance Profiles.
 *
 * ## Usage
 * ```hcl
 * module "redpanda_instance_profile" {
 *   source = "../../../modules/databricks/instance-profile"
 *
 *   name = "hermes-preprod-ctl-dev-ingestion-instance-profile"
 *
 *   s3_read_bucket_arns = [
 *     "arn:aws:s3:::hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"
 *   ]
 *
 *   tags = {
 *     Project   = "hermes"
 *     ManagedBy = "terraform"
 *   }
 * }
 * ```
 */

# ==============================================================================
# IAM ROLE + INSTANCE PROFILE
# ==============================================================================

module "iam_role" {
  source = "../../iam/role"

  name             = var.name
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

  inline_policies = {
    s3-read-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "ListBuckets"
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = var.s3_read_bucket_arns
        },
        {
          Sid    = "ReadObjects"
          Effect = "Allow"
          Action = [
            "s3:GetObject",
            "s3:GetObjectVersion"
          ]
          Resource = [for arn in var.s3_read_bucket_arns : "${arn}/*"]
        }
      ]
    })
  }

  tags = var.tags
}

# ==============================================================================
# DATABRICKS INSTANCE PROFILE REGISTRATION
# ==============================================================================

resource "databricks_instance_profile" "this" {
  instance_profile_arn     = module.iam_role.instance_profile_arn
  is_meta_instance_profile = var.is_meta_instance_profile
}
