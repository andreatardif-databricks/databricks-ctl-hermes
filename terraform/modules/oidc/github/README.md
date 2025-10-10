# GitHub OIDC Module

Reusable Terraform module for creating GitHub Actions OIDC authentication to AWS.

## What This Creates

- **OIDC Provider**: Trusts GitHub's identity system (`token.actions.githubusercontent.com`)
- **IAM Role**: Role that GitHub Actions can assume
- **IAM Policy**: Custom permissions attached to the role

## Usage

```hcl
module "github_oidc" {
  source = "../../modules/oidc/github"

  name_prefix = "hermes-data-sandbox"
  github_repo = "CrisisTextLine/hermes"

  iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:PutImage"
        ]
        Resource = "*"
      }
    ]
  })

  common_tags = {
    Owner   = "data-eng-team"
    Purpose = "ci-cd"
  }
}
```

## Inputs

| Name | Description | Type | Required |
|------|-------------|------|----------|
| `name_prefix` | Prefix for resource names | string | yes |
| `github_repo` | GitHub repo in format 'owner/repo' | string | yes |
| `iam_policy_json` | IAM policy JSON for permissions | string | yes |
| `common_tags` | Tags to apply to resources | map(string) | no |

## Outputs

| Name | Description |
|------|-------------|
| `provider_arn` | ARN of the OIDC provider |
| `role_arn` | ARN of the IAM role |
| `role_name` | Name of the IAM role |

## Security

- Role can ONLY be assumed by the specified GitHub repository
- Temporary credentials expire in 1 hour
- No long-lived access keys required
- Uses OpenID Connect for authentication

## References

- [GitHub Actions OIDC Documentation](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [AWS IAM OIDC Documentation](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html)
