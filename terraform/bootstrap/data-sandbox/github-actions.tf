# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE
# ==============================================================================
# This creates an OIDC provider for GitHub Actions to authenticate to AWS
# without storing long-lived credentials in GitHub Secrets.
#
# GitHub Actions will use this to:
# - Build and push Docker images to ECR
# - Update Lambda function code
#
# Security: Uses OpenID Connect (OIDC) federation instead of static credentials

module "github_oidc" {
  source = "../../modules/oidc/github"
  count  = var.create_github_oidc_provider ? 1 : 0

  name_prefix = "${var.project_name}-${var.environment}"
  github_org  = "CrisisTextLine"
  github_repo = var.github_repo

  # IAM policy for GitHub Actions - ECR and Lambda permissions
  iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRAuthentication"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken"
        ]
        Resource = "*"
      },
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
        Resource = "arn:aws:ecr:${var.aws_region}:*:repository/${var.project_name}-${var.environment}-*"
      },
      {
        Sid    = "LambdaUpdate"
        Effect = "Allow"
        Action = [
          "lambda:GetFunction",
          "lambda:UpdateFunctionCode",
          "lambda:GetFunctionConfiguration"
        ]
        Resource = "arn:aws:lambda:${var.aws_region}:*:function:${var.project_name}-${var.environment}-*"
      },
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "*"
      }
    ]
  })

  common_tags = local.common_tags
}
