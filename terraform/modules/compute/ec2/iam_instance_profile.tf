# ==============================================================================
# IAM - Flexible IAM Role and Policy Configuration
# ==============================================================================

# IAM role for EC2 instance
resource "aws_iam_role" "this" {
  count = var.create_iam_instance_profile ? 1 : 0

  name        = local.iam_role_name
  description = var.iam_role_description

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })

  tags = local.iam_role_tags
}

# IAM instance profile
resource "aws_iam_instance_profile" "this" {
  count = var.create_iam_instance_profile ? 1 : 0

  name = local.iam_profile_name
  role = aws_iam_role.this[0].name

  tags = local.iam_role_tags
}

# Attach SSM policy for Session Manager access (optional)
resource "aws_iam_role_policy_attachment" "ssm" {
  count = var.create_iam_instance_profile && var.enable_ssm ? 1 : 0

  role       = aws_iam_role.this[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Attach additional managed policies
resource "aws_iam_role_policy_attachment" "additional" {
  count = var.create_iam_instance_profile ? length(var.additional_iam_policy_arns) : 0

  role       = aws_iam_role.this[0].name
  policy_arn = var.additional_iam_policy_arns[count.index]
}

# Custom inline policy (optional)
resource "aws_iam_role_policy" "custom" {
  count = var.create_iam_instance_profile && var.custom_iam_policy_json != null ? 1 : 0

  name   = var.custom_iam_policy_name
  role   = aws_iam_role.this[0].id
  policy = var.custom_iam_policy_json
}
