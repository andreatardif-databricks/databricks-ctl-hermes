/**
 * # IAM Policy Module
 *
 * Creates a managed IAM policy that can be attached to roles, users, or groups.
 * Use this for reusable policies that may be shared across multiple principals.
 */

resource "aws_iam_policy" "this" {
  name        = var.name
  description = var.description
  path        = var.path
  policy      = var.policy

  tags = var.tags
}
