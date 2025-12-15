# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR DATABRICKS
# ==============================================================================
# This creates an OIDC provider for GitHub Actions to authenticate to AWS
# for accessing Databricks workspace credentials from Secrets Manager.
#
# Security: Uses OpenID Connect (OIDC) federation instead of static credentials

module "github_oidc" {
  source = "../../modules/oidc/github"
  count  = var.create_github_oidc_provider ? 1 : 0

  name_prefix          = "${var.project_name}-${data.aws_region.current.name}"
  github_org           = var.github_org
  github_repo          = var.github_repo
  create_oidc_provider = var.create_oidc_provider

  # IAM policy for GitHub Actions - Databricks Secrets Manager access
  iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowReadDatabricksSecrets"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = local.databricks_secret_arns
      },
      {
        Sid    = "AllowListSecrets"
        Effect = "Allow"
        Action = [
          "secretsmanager:ListSecrets"
        ]
        Resource = "*"
      }
    ]
  })

  common_tags = local.common_tags
}
