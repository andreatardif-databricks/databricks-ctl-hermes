# ==============================================================================
# GITHUB OIDC MODULE
# ==============================================================================
# Reusable module for GitHub Actions OIDC authentication to AWS
# Creates OIDC provider (if needed) and IAM role for GitHub Actions to assume

# Get AWS account ID for constructing ARN
data "aws_caller_identity" "current" {}

locals {
  oidc_provider_url = "https://token.actions.githubusercontent.com"

  # Construct the ARN for GitHub OIDC provider
  # If we're creating it, use the resource ARN; otherwise construct from account ID
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/token.actions.githubusercontent.com"

  # Support both single repo (deprecated) and list of repos
  # If github_repos is provided, use it; otherwise fall back to github_repo for backward compatibility
  repos = length(var.github_repos) > 0 ? var.github_repos : (var.github_repo != null ? [var.github_repo] : [])

  # Build the list of repo patterns for the trust policy
  repo_patterns = [for repo in local.repos : "repo:${var.github_org}/${repo}:*"]
}

# GitHub OIDC Provider - only create if create_oidc_provider is true
# Set to false if another team/project already created the GitHub OIDC provider in this account
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com"
  ]

  # GitHub's OIDC thumbprints
  # These are GitHub's public certificate thumbprints and rarely change
  # Source: https://github.blog/changelog/2023-06-27-github-actions-update-on-oidc-integration-with-aws/
  # comment out since no longer needed after discussing with the team
  # thumbprint_list = [
  #  "6938fd4d98bab03faadb97b34396831e3780aea1",
  #  "1c58a3a8518e8759bf075b76b750d4f2df264fcd"
  # ]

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
          Federated = local.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            # Allow the specified repositories to assume this role
            # Format: "repo:owner/repo:*" allows all branches/tags
            "token.actions.githubusercontent.com:sub" = local.repo_patterns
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
