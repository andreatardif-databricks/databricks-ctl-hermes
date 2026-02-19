locals {
  role_name = var.create_role ? aws_iam_role.this[0].name : var.existing_role_name
}

data "aws_iam_policy_document" "assume_role" {
  count = var.create_role ? 1 : 0

  source_policy_documents = var.assume_role_policy_json != null ? [var.assume_role_policy_json] : []

  dynamic "statement" {
    for_each = length(var.assumable_role_arns) > 0 ? [1] : []
    content {
      effect  = "Allow"
      actions = ["sts:AssumeRole"]
      principals {
        type        = "AWS"
        identifiers = var.assumable_role_arns
      }
    }
  }
}

resource "aws_iam_role" "this" {
  count = var.create_role ? 1 : 0

  name = var.name
  path = var.path

  assume_role_policy   = data.aws_iam_policy_document.assume_role[0].json
  max_session_duration = var.max_session_duration
  tags                 = var.tags
}

resource "aws_iam_role_policy_attachment" "attachments" {
  for_each = var.policy_arns

  role       = local.role_name
  policy_arn = each.value
}

resource "aws_iam_role_policy" "inline" {
  for_each = var.inline_policies

  name   = each.key
  role   = local.role_name
  policy = each.value
}

resource "aws_iam_instance_profile" "this" {
  count = var.create_role && var.instance_profile ? 1 : 0

  name = aws_iam_role.this[0].name
  role = aws_iam_role.this[0].name
}
