# GitHub Actions AWS Authentication Setup

## Overview

This guide shows you how to set up **secure, keyless authentication** from GitHub Actions to AWS using **OpenID Connect (OIDC)**.

**No secrets or access keys stored in GitHub!** 🔐

## What is OIDC and Why Use It?

### Traditional Approach (DON'T DO THIS)
```
1. Create AWS IAM user
2. Generate access key + secret key
3. Store in GitHub Secrets
4. Keys never expire, hard to rotate
5. If leaked = security breach
```

### Modern Approach (OIDC - DO THIS) ✅
```
1. AWS trusts GitHub's OIDC provider
2. GitHub Actions gets temporary token from GitHub
3. Exchanges token with AWS for temporary credentials
4. Credentials expire in 1 hour automatically
5. No long-lived secrets to leak!
```

## Architecture

```
┌─────────────────┐      1. Request token      ┌──────────────────┐
│                 │ ────────────────────────> │                  │
│ GitHub Actions  │                            │ GitHub OIDC      │
│  Workflow       │ <──────────────────────── │ Provider         │
│                 │      2. OIDC token         │                  │
└─────────────────┘                            └──────────────────┘
         │
         │ 3. Assume role with token
         ↓
┌─────────────────┐      4. Verify token       ┌──────────────────┐
│                 │ ────────────────────────> │                  │
│ AWS STS         │                            │ IAM OIDC Provider│
│                 │ <──────────────────────── │ (in AWS)         │
└─────────────────┘      5. Trust verified     └──────────────────┘
         │
         │ 6. Return temporary credentials
         ↓
┌─────────────────┐
│ AWS Resources   │
│ (ECR, Lambda)   │
└─────────────────┘
```

## Step-by-Step Setup

### Step 1: Get the Role ARN

After the bootstrap terraform has been applied (creates OIDC provider and IAM role), get the role ARN:

```bash
cd terraform/bootstrap/data-sandbox
tofu output github_actions_role_arn
```

Example output:
```
arn:aws:iam::851725615284:role/hermes-data-sandbox-github-actions
```

**What was created:**
- ✅ AWS IAM OIDC Provider for GitHub (trusts `token.actions.githubusercontent.com`)
- ✅ IAM Role: `hermes-data-sandbox-github-actions`
- ✅ Policy with permissions for:
  - ECR: Push/pull Docker images
  - Lambda: Update function code
  - CloudWatch: View logs

**Security features:**
- Role can ONLY be assumed by the `CrisisTextLine/hermes` repository
- Temporary credentials expire in 1 hour
- No long-lived access keys

### Step 2: Add Role ARN to GitHub

Add the role ARN to GitHub (as a secret or environment variable):

**Via GitHub Web UI:**
1. Go to https://github.com/CrisisTextLine/hermes/settings/secrets/actions
2. Click "New repository secret" (or use GitHub Environments for better organization)
3. Name: `AWS_ROLE_ARN`
4. Value: `arn:aws:iam::851725615284:role/hermes-data-sandbox-github-actions`
5. Click "Add secret"

**Note:** Consider using [GitHub Environments](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment) to organize variables per AWS account (e.g., `data-sandbox`, `production`).

## What Permissions Does the Role Have?

The `hermes-data-sandbox-github-actions` role has:

| Permission | What it allows | Why needed |
|------------|----------------|------------|
| `ecr:GetAuthorizationToken` | Get Docker login token | Login to ECR |
| `ecr:PutImage` | Push images | Upload Lambda Docker images |
| `ecr:BatchCheckLayerAvailability` | Check if layers exist | Optimize image uploads |
| `lambda:GetFunction` | Read Lambda config | Check if Lambda exists |
| `lambda:UpdateFunctionCode` | Update Lambda code | Deploy new image to Lambda |
| `logs:DescribeLogGroups` | List log groups | View deployment logs |

**Scoped to:** Only resources matching `hermes-data-sandbox-*`

## Security Best Practices

✅ **What we're doing right:**
- Using OIDC instead of static credentials
- Least privilege permissions (only ECR + Lambda)
- Repository-specific trust (only CrisisTextLine/hermes)
- Temporary credentials (expire in 1 hour)
- Resource scope (only hermes-data-sandbox-* resources)

❌ **What we're NOT doing (good!):**
- NOT storing AWS access keys in GitHub
- NOT giving admin permissions
- NOT allowing access from other repositories
- NOT using long-lived credentials

## Troubleshooting

### Error: "Not authorized to perform sts:AssumeRoleWithWebIdentity"

**Cause:** Role trust policy doesn't match the repository or workflow.

**Fix:** Verify the role trust policy includes your repository:
```bash
aws iam get-role --role-name hermes-data-sandbox-github-actions \
  --query 'Role.AssumeRolePolicyDocument'
```

Should show: `"repo:CrisisTextLine/hermes:*"`

### Error: "User: arn:aws:sts::xxx:assumed-role/... is not authorized to perform ecr:PutImage"

**Cause:** Role lacks necessary ECR permissions.

**Fix:** Re-apply the bootstrap terraform:
```bash
cd terraform/bootstrap/data-sandbox
tofu apply
```

### Error: "Error: Credentials could not be loaded"

**Cause:** Missing `id-token: write` permission in workflow.

**Fix:** Add to workflow:
```yaml
permissions:
  id-token: write
  contents: read
```

## Comparison: OIDC vs Access Keys

| Aspect | OIDC (Our Setup) | Access Keys |
|--------|------------------|-------------|
| **Security** | ✅ Excellent | ❌ Poor |
| **Credential Lifetime** | 1 hour | Forever (until rotated) |
| **Rotation** | Automatic | Manual |
| **Compromise Impact** | Minimal (expires soon) | Severe (full access) |
| **Audit Trail** | Clear (role assumption) | Harder to trace |
| **GitHub Secrets** | 1 (role ARN only) | 2 (key + secret) |
| **Best Practice** | ✅ Yes | ❌ No (deprecated) |

## References

- [AWS IAM OIDC Documentation](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html)
- [GitHub Actions OIDC](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [aws-actions/configure-aws-credentials](https://github.com/aws-actions/configure-aws-credentials)
- [GitHub Environments Documentation](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment)
