# ==============================================================================
# GITHUB OIDC MODULE
# ==============================================================================
# Reusable module for GitHub Actions OIDC authentication to AWS
# Creates an OIDC provider and IAM role for GitHub Actions to assume

# GitHub OIDC Provider
resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com"
  ]

  # GitHub's OIDC thumbprints
  # These are GitHub's public certificate thumbprints and rarely change
  # Source: https://github.blog/changelog/2023-06-27-github-actions-update-on-oidc-integration-with-aws/
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd"
  ]

  tags = merge(var.common_tags, {
    Name    = "${var.name_prefix}-github-oidc"
    Purpose = "github-actions-authentication"
  })
}

# IAM Role for GitHub Actions
resource "aws_iam_role" "github_actions" {
  name = "${var.name_prefix}-github-actions"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            # Allow the specified repository to assume this role
            # Format: "repo:owner/repo:*" allows all branches/tags
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_org}/${var.github_repo}:*"
          }
        }
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.name_prefix}-github-actions"
    Purpose = "github-actions-deployment"
    Access  = "github-actions-only"
  })
}

# Attach custom policy to the role
resource "aws_iam_role_policy" "github_actions" {
  name = "${var.name_prefix}-github-actions-policy"
  role = aws_iam_role.github_actions.id

  policy = var.iam_policy_json

  lifecycle {
    precondition {
      condition     = var.iam_policy_json != null && var.iam_policy_json != ""
      error_message = "iam_policy_json must be provided and cannot be empty"
    }
  }
}
