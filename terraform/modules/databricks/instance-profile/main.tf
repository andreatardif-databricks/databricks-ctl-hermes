/**
 * # Databricks Instance Profile Module
 *
 * Creates an IAM role + instance profile for Databricks classic compute
 * and registers it with Databricks so it can be selected in cluster/pipeline
 * configurations under Admin Settings > Instance Profiles.
 *
 * Accepts managed policy ARNs so policies can be shared across multiple
 * instance profiles without duplication.
 *
 * ## Usage
 * ```hcl
 * module "redpanda_instance_profile" {
 *   source = "../../../modules/databricks/instance-profile"
 *
 *   name = "hermes-preprod-ctl-dev-ingestion-instance-profile"
 *
 *   policy_arns = {
 *     redpanda-read = aws_iam_policy.redpanda_preprod_read.arn
 *   }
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

  policy_arns = var.policy_arns

  tags = var.tags
}

# ==============================================================================
# DATABRICKS INSTANCE PROFILE REGISTRATION
# ==============================================================================

resource "databricks_instance_profile" "this" {
  instance_profile_arn     = module.iam_role.instance_profile_arn
  is_meta_instance_profile = var.is_meta_instance_profile
}
