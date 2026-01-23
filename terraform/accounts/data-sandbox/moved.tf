# ==============================================================================
# TERRAFORM STATE MOVES
# ==============================================================================
# These moved blocks handle resource renames from module refactoring.
# They update Terraform state without destroying/recreating AWS resources.
#
# Background: The Lambda module was generalized in commit ee6f00af (Dec 2025)
# to use generic resource names (aws_lambda_function.this) instead of
# specific names (aws_lambda_function.chimera_cdc_reader). This rename
# was never applied to data-sandbox, so Terraform sees destroy + create.
#
# These blocks tell Terraform the resources are the same, just renamed.
# Safe to remove after first successful apply (they become no-ops).
# ==============================================================================

# Lambda function
moved {
  from = module.chimera_cdc_reader_lambda.aws_lambda_function.chimera_cdc_reader
  to   = module.chimera_cdc_reader_lambda.aws_lambda_function.this
}

# IAM role for Lambda execution
moved {
  from = module.chimera_cdc_reader_lambda.aws_iam_role.chimera_cdc_reader
  to   = module.chimera_cdc_reader_lambda.aws_iam_role.this
}

# Custom IAM policy attached to Lambda role
moved {
  from = module.chimera_cdc_reader_lambda.aws_iam_role_policy.chimera_cdc_reader_custom
  to   = module.chimera_cdc_reader_lambda.aws_iam_role_policy.custom
}

# Basic Lambda execution policy attachment
moved {
  from = module.chimera_cdc_reader_lambda.aws_iam_role_policy_attachment.chimera_cdc_reader_basic
  to   = module.chimera_cdc_reader_lambda.aws_iam_role_policy_attachment.basic
}

# CloudWatch log group for Lambda
moved {
  from = module.chimera_cdc_reader_lambda.aws_cloudwatch_log_group.chimera_cdc_reader
  to   = module.chimera_cdc_reader_lambda.aws_cloudwatch_log_group.this
}
