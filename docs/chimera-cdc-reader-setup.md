# Chimera CDC Reader - Setup Summary

## ✅ What's Been Created

### 1. Terraform Module (`terraform/modules/compute/lambda/`)
- **ECR Repository**: Container registry for Lambda Docker images
- **Lambda Function**: chimera-cdc-reader with container image support
- **IAM Role**: Lambda execution role with basic permissions
- **CloudWatch Logs**: Log group for Lambda function logs

### 2. Lambda Function Code (`lambdas/chimera-cdc-reader/`)
- **Dockerfile**: Multi-stage build for Python 3.12 Lambda
- **app.py**: Hello World Lambda handler (ready to extend)
- **README.md**: Documentation for local development and deployment

### 3. GitHub Actions Workflow (`.github/workflows/lambda-build-push.yml`)
- Automatically builds and pushes Docker images to ECR
- Triggers on:
  - Push to main or feature/aws-native-sol branches
  - Changes to lambdas/chimera-cdc-reader/** files
  - Manual workflow dispatch
- Updates Lambda function automatically after push to main

### 4. Scripts (`scripts/`)
- **test-ecr-permissions.sh**: Validates ECR access and permissions

## ✅ ECR Repository Status

**Repository Created Successfully!**
- **Name**: `hermes-data-sandbox-chimera-cdc-reader`
- **URL**: `851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader`
- **Region**: us-east-1
- **Permissions**: ✅ Full access (create, push, pull)

## 🚀 Next Steps

### 1. Import ECR Repository into Terraform

Since we manually created the ECR repository, you should import it into Terraform:

\`\`\`bash
cd terraform/accounts/data-sandbox

# Add the compute module to main.tf first (see below)

# Then import the existing ECR repository
tofu import 'module.compute.aws_ecr_repository.chimera_cdc_reader' hermes-data-sandbox-chimera-cdc-reader
\`\`\`

### 2. Add Compute Module to Infrastructure

Add this to `terraform/accounts/data-sandbox/main.tf`:

\`\`\`hcl
module "compute" {
  source = "../../modules/compute"

  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  common_tags  = var.common_tags

  # Lambda configuration
  lambda_timeout     = 300  # 5 minutes
  lambda_memory_size = 512  # MB
  log_retention_days = 30
  log_level          = "INFO"

  # Optional: VPC configuration for database access
  # vpc_config = {
  #   subnet_ids         = module.estuary_vpc.private_subnet_ids
  #   security_group_ids = [module.estuary_vpc.security_group_id]
  # }
}
\`\`\`

### 3. Deploy Infrastructure

\`\`\`bash
cd terraform/accounts/data-sandbox
tofu init
tofu plan
# Review the plan, then apply
tofu apply
\`\`\`

### 4. Build and Push Initial Docker Image

Option A: **Let GitHub Actions do it** (recommended)
\`\`\`bash
git add .
git commit -m "Add Lambda function with Docker support"
git push origin feature/aws-native-sol
\`\`\`

Option B: **Manual push** (requires Docker running locally)
\`\`\`bash
# Authenticate to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 851725615284.dkr.ecr.us-east-1.amazonaws.com

# Build and push
cd lambdas/chimera-cdc-reader
docker build -t chimera-cdc-reader:latest .
docker tag chimera-cdc-reader:latest 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest
docker push 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest
\`\`\`

### 5. Configure GitHub Actions (for automated builds)

Add these secrets to your GitHub repository:
- **AWS_ROLE_ARN**: IAM role ARN for GitHub Actions to assume
  - The role needs permissions to push to ECR and update Lambda

Create the GitHub OIDC provider and role if you haven't already:
\`\`\`hcl
# This would go in bootstrap or a separate github-integration module
resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

resource "aws_iam_role" "github_actions" {
  name = "github-actions-lambda-deploy"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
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
          "token.actions.githubusercontent.com:sub" = "repo:CrisisTextLine/hermes:*"
        }
      }
    }]
  })
}
\`\`\`

### 6. Test the Lambda Function

\`\`\`bash
# Invoke the function
aws lambda invoke --function-name hermes-data-sandbox-chimera-cdc-reader \
  --payload '{"test": "event"}' \
  response.json

# View the response
cat response.json

# Check logs
aws logs tail /aws/lambda/hermes-data-sandbox-chimera-cdc-reader --follow
\`\`\`

## 📝 Module Variables

The compute module accepts these variables:

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `lambda_timeout` | number | 300 | Lambda timeout in seconds |
| `lambda_memory_size` | number | 512 | Lambda memory in MB |
| `lambda_environment_variables` | map(string) | {} | Additional env vars |
| `log_level` | string | "INFO" | Logging level |
| `log_retention_days` | number | 30 | CloudWatch retention |
| `vpc_config` | object | null | VPC configuration |

## 📊 Module Outputs

| Output | Description |
|--------|-------------|
| `lambda_function_arn` | ARN of the Lambda function |
| `lambda_function_name` | Name of the Lambda function |
| `ecr_repository_url` | URL of the ECR repository |
| `lambda_role_arn` | ARN of the Lambda execution role |

## 🔐 Security Notes

- Lambda runs with minimal permissions (basic execution role)
- ECR repository has image scanning enabled
- Container images are encrypted at rest (AES256)
- CloudWatch logs have 30-day retention
- Add specific permissions to the Lambda role as needed

## 🐛 Troubleshooting

### Lambda shows "Image not found" error
- Make sure you've pushed an image to ECR
- Check the image URI in Lambda configuration
- Verify the image tag exists in ECR

### GitHub Actions fails to push to ECR
- Verify AWS_ROLE_ARN secret is set correctly
- Check that the IAM role has ECR push permissions
- Ensure OIDC provider is configured

### Docker build fails locally
- Make sure Docker is running
- Check Dockerfile syntax
- Verify base image is accessible
\`\`\`

## 📚 Additional Resources

- [AWS Lambda Container Images](https://docs.aws.amazon.com/lambda/latest/dg/images-create.html)
- [ECR Repository Policies](https://docs.aws.amazon.com/AmazonECR/latest/userguide/repository-policies.html)
- [GitHub Actions AWS Authentication](https://github.com/aws-actions/configure-aws-credentials)
