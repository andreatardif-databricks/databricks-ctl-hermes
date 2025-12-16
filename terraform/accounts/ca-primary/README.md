# KHP Webchat Export Infrastructure - ca-primary Account

This Terraform configuration creates the infrastructure for exporting KHP webchat data from the Platform database to a cross-account S3 bucket.

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────────────────┐
│                    CTL ca-primary Account (347084598518)                   │
│                                                                            │
│  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
│  │  Lambda         │───▶│  MySQL RDS      │    │ Secrets Manager │        │
│  │  khp-webchat-   │    │  (Platform DB)  │    │ (encryption key │        │
│  │  export         │◀───────────────────────────│  & DB creds)    │        │
│  └────────┬────────┘    └─────────────────┘    └─────────────────┘        │
│           │                                                                │
│           │ S3 PutObject (cross-account)                                   │
└───────────┼────────────────────────────────────────────────────────────────┘
            │
            ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                         KHP AWS Account (TBD)                              │
│  ┌──────────────────────────────────────────────────────────────────────┐  │
│  │  S3 Bucket (SSE-S3)  └── ctl-exports/khp_webchat_export_2025.csv     │  │
│  └──────────────────────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────────────────┘
```

## Components

### 1. ECR Repository
- **Module**: `terraform/modules/ecr`
- **Purpose**: Stores Lambda container images built by GitHub Actions
- **Repository**: `hermes-ca-primary-khp-webchat-export`
- **Features**: Image scanning enabled, mutable tags for development

### 2. Lambda Function
- **Name**: `hermes-ca-primary-khp-webchat-export`
- **Runtime**: Python 3.12 (container image)
- **Memory**: 512MB
- **Timeout**: 5 minutes
- **VPC**: Runs in private subnets with RDS access
- **Invocation**: Manual only (no triggers, no public endpoints)

### 3. IAM Role & Policies
The Lambda execution role has permissions for:
- CloudWatch Logs (basic Lambda execution)
- VPC networking (ENI management)
- Secrets Manager read (encryption key and DB credentials)
- Cross-account S3 write (CSV delivery to KHP)

### 4. Security Group
- **Egress to RDS**: Port 3306 (MySQL)
- **Egress to AWS APIs**: Port 443 (HTTPS) for Secrets Manager and S3

### 5. CloudWatch Logs
- **Log Group**: `/aws/lambda/hermes-ca-primary-khp-webchat-export`
- **Retention**: 30 days

## Prerequisites

### From INFRA Team (Internal - TBD)

| Item | Status | Variable |
|------|--------|----------|
| VPC ID | ⚠️ TBD | `vpc_id` |
| Subnet IDs | ⚠️ TBD | `subnet_ids` |
| RDS Security Group | ⚠️ TBD | `rds_security_group_id` |
| Encryption Key Secret ARN | ⚠️ TBD | `encryption_key_secret_arn` |
| DB Credentials Secret ARN | ⚠️ TBD | `db_credentials_secret_arn` |

### From KHP (External - Pending)

| Item | Status | Variable |
|------|--------|----------|
| AWS Account ID | ⏳ Pending | `khp_aws_account_id` |
| S3 Bucket Name | ⏳ Pending | `khp_s3_bucket_name` |
| S3 Prefix | ⏳ Pending | `khp_s3_prefix` |

## Usage

### 1. Update Configuration Values

Edit `terraform.tfvars` and replace all TBD values with actual values from INFRA team and KHP.

### 2. Initialize Terraform

```bash
cd terraform/accounts/ca-primary
tofu init
```

### 3. Plan Changes

```bash
tofu plan
```

### 4. Apply Infrastructure

```bash
tofu apply
```

### 5. Deploy Lambda Code

After Terraform creates the ECR repository, the GitHub Actions workflow (`.github/workflows/khp-webchat-export.yml`) will build and push the Lambda container image on commits to the `DATA-1621/khp-lambda-export-architecture` branch.

### 6. Manual Invocation

Once the Lambda function is deployed and the container image is pushed, invoke it manually:

```bash
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 \
  --profile ca-primary \
  response.json
```

Or use the output command:
```bash
tofu output manual_invocation_command
```

## Security Considerations

### Secrets Management
- Encryption key and DB credentials are stored in Secrets Manager
- Lambda reads secrets at runtime using IAM permissions
- Secrets are never exposed in logs or Terraform state

### Network Security
- Lambda runs in private VPC subnets (no internet access needed)
- Security group restricts traffic to RDS and AWS APIs only
- Cross-account S3 access uses IAM policies, not bucket policies

### Data Security
- CSV files are encrypted in transit (HTTPS)
- S3 server-side encryption (SSE-S3) required via IAM condition
- IP addresses are decrypted in-memory only (not logged)

### Audit Trail
- All Lambda invocations logged to CloudWatch
- CloudTrail captures API calls (S3 writes, Secrets Manager reads)
- 30-day log retention for forensics

## Outputs

After applying, Terraform provides:

| Output | Description |
|--------|-------------|
| `ecr_repository_url` | ECR repository URL for Lambda images |
| `lambda_function_name` | Lambda function name |
| `lambda_function_arn` | Lambda function ARN |
| `lambda_role_arn` | Lambda execution role ARN |
| `cloudwatch_log_group_name` | CloudWatch log group name |
| `lambda_security_group_id` | Lambda security group ID |
| `manual_invocation_command` | AWS CLI command to invoke Lambda |

## Design Rationale

### Why This Approach?

1. **Reuse Existing Modules**: Uses hermes ECR module pattern instead of creating new modules
2. **Minimal IAM Permissions**: Follows least-privilege principle with specific resource ARNs
3. **VPC for RDS Access**: Lambda in VPC ensures secure database connectivity
4. **Cross-Account S3**: Cleaner than bucket policies; KHP manages their own bucket
5. **Manual Invocation**: No triggers = no accidental runs = better cost and security control
6. **Secrets Manager**: Centralized secrets management with audit trail

### Alternative Approaches Considered

| Approach | Why Not Used |
|----------|--------------|
| Bastion host + script | Requires SSH access, manual process, less auditable |
| Database export | Requires DB admin access, difficult to automate decryption |
| API Gateway + Lambda | Unnecessary complexity for one-time manual export |
| ECS task | Overkill for simple export, more expensive than Lambda |

## Troubleshooting

### Lambda Can't Connect to RDS
- Verify VPC and subnet IDs are correct
- Check security group allows Lambda → RDS traffic
- Verify RDS is in the same VPC or accessible via peering

### Lambda Can't Read Secrets
- Verify secret ARNs are correct
- Check IAM policy grants `secretsmanager:GetSecretValue`
- Verify secrets exist in ca-primary account

### Lambda Can't Write to S3
- Verify KHP bucket exists and is accessible
- Check KHP bucket policy allows cross-account writes
- Verify IAM policy has correct bucket ARN

### Container Image Not Found
- Run GitHub Actions workflow to build and push image
- Check ECR repository has images tagged with `:latest`
- Verify Lambda function has correct image URI

## Related Documentation

- [Architecture Document](../../../docs/khp-webchat-export-lambda-architecture.md)
- [Lambda Code](../../../lambdas/khp-webchat-export/)
- [GitHub Actions Workflow](../../../.github/workflows/khp-webchat-export.yml)

## Maintenance

### Updating Lambda Code
1. Commit changes to `lambdas/khp-webchat-export/`
2. GitHub Actions automatically builds and pushes new image
3. Lambda picks up new image on next invocation (due to `ignore_changes` lifecycle)
4. Manually update image URI if needed: `tofu apply`

### Rotating Secrets
1. Update secrets in Secrets Manager
2. No Terraform changes needed
3. Lambda reads new secrets on next invocation

### Changing VPC/Subnets
1. Update `vpc_id`, `subnet_ids`, or `rds_security_group_id` in `terraform.tfvars`
2. Run `tofu apply`
3. Lambda function will be updated with new VPC configuration
