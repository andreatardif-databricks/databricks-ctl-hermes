# ==============================================================================
# REDPANDA S3 ACCESS - IAM USER AND ACCESS KEYS
# ==============================================================================
# Creates IAM user with access keys for Redpanda Connect to write to S3
# Uses the reusable IAM user module which automatically:
# - Creates IAM user
# - Generates access keys
# - Stores keys in AWS Secrets Manager
# - Attaches policies

module "redpanda_s3_pipeline_user" {
  source = "../../../modules/iam/user"

  name = "redpanda-s3-pipeline-${var.environment}"
  path = "/service-accounts/"

  # Attach S3 access policy
  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.policy_arn
  }

  # Secrets Manager configuration
  secret_path                   = "redpanda/iam-users"
  secret_recovery_window_in_days = 7

  tags = merge(
    var.common_tags,
    {
      Name    = "redpanda-s3-pipeline-user"
      Purpose = "redpanda-connect-s3-access"
    }
  )
}
