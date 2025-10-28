# ==============================================================================
# LOCALS - Computed Values and Conditional Logic
# ==============================================================================

locals {
  # Resource naming
  instance_name_prefix = "${var.project_name}-${var.environment}-${var.instance_name}"
  security_group_name  = var.security_group_name != null ? var.security_group_name : "${local.instance_name_prefix}-sg"
  iam_role_name        = var.iam_role_name != null ? var.iam_role_name : "${local.instance_name_prefix}-role"
  iam_profile_name     = "${local.instance_name_prefix}-profile"

  # User data handling - prioritize base64, then template, then null
  user_data = (
    var.user_data_base64 != null ? var.user_data_base64 :
    var.user_data_template_path != null ? (
      length(var.user_data_template_vars) > 0 ?
      templatefile(var.user_data_template_path, var.user_data_template_vars) :
      file(var.user_data_template_path)
    ) :
    null
  )

  # Security group IDs to use
  security_group_ids = var.create_security_group ? concat([aws_security_group.this[0].id], var.security_group_ids) : var.security_group_ids

  # IAM instance profile to use
  iam_instance_profile = var.create_iam_instance_profile ? aws_iam_instance_profile.this[0].name : var.iam_instance_profile_arn

  # Merged tags
  instance_tags = merge(
    var.common_tags,
    var.additional_tags,
    {
      Name        = "${local.instance_name_prefix}-ec2"
      Purpose     = var.purpose
      Environment = var.environment
      Project     = var.project_name
    }
  )

  security_group_tags = merge(
    var.common_tags,
    {
      Name        = local.security_group_name
      Purpose     = var.purpose
      Environment = var.environment
      Project     = var.project_name
    }
  )

  iam_role_tags = merge(
    var.common_tags,
    {
      Name        = local.iam_role_name
      Purpose     = var.purpose
      Environment = var.environment
      Project     = var.project_name
    }
  )

  # AMI selection logic
  use_custom_ami        = var.ami_id != null || var.ami_filter != null
  ami_id                = var.ami_id != null ? var.ami_id : (var.ami_filter != null ? data.aws_ami.custom[0].id : data.aws_ami.amazon_linux_2023[0].id)
  
  # Database connection flag
  enable_database_access = var.database_config != null
}
