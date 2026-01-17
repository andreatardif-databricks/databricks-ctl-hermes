# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR DATABRICKS
# ==============================================================================
# This creates an OIDC provider for GitHub Actions to authenticate to AWS
# without storing long-lived credentials in GitHub Secrets.
#
# GitHub Actions will use this to:
# - Build and push Docker images to ECR (Lambda container images)
# - Update Lambda function code
# - Access Secrets Manager for Databricks credentials
#
# Security: Uses OpenID Connect (OIDC) federation instead of static credentials

module "github_oidc" {
  source = "../../modules/oidc/github"
  count  = var.create_github_oidc_provider ? 1 : 0

  name_prefix  = "${var.project_name}-${data.aws_region.current.name}"
  github_org   = var.github_org
  github_repos = var.github_repos

  # IAM policy for GitHub Actions - ECR, Lambda, and Secrets Manager access
  iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # ECR Authentication - required for docker login
      {
        Sid    = "ECRAuthentication"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken"
        ]
        Resource = "*"
      },
      # ECR Push/Pull - for Lambda container images
      {
        Sid    = "ECRPushPull"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:CompleteLayerUpload",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:DescribeRepositories",
          "ecr:DescribeImages",
          "ecr:ListImages"
        ]
        Resource = "arn:aws:ecr:${local.region}:${local.account_id}:repository/${var.project_name}-${var.environment}-*"
      },
      # Lambda Update - for updating Lambda function code after image push
      {
        Sid    = "LambdaUpdate"
        Effect = "Allow"
        Action = [
          "lambda:GetFunction",
          "lambda:UpdateFunctionCode",
          "lambda:GetFunctionConfiguration",
          "lambda:GetFunctionUrlConfig",
          "lambda:InvokeFunction"
        ]
        Resource = [
          "arn:aws:lambda:${local.region}:${local.account_id}:function:${var.project_name}-${var.environment}-*",
          "arn:aws:lambda:${local.region}:${local.account_id}:function:ctl-dev-*",
          "arn:aws:lambda:${local.region}:${local.account_id}:function:ctl-stage-*",
          "arn:aws:lambda:${local.region}:${local.account_id}:function:ctl-prod-*"
        ]
      },
      # CloudWatch Logs - for viewing Lambda logs
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "*"
      },
      # Secrets Manager - for Databricks credentials access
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
