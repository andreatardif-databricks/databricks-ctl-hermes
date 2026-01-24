# API Gateway CloudWatch IAM Role

## Overview

This document describes the account-level IAM role configuration required for API Gateway CloudWatch logging.

## Architecture

The `aws_api_gateway_account` resource configures CloudWatch logging at the **AWS account level**, not per API Gateway. This is an AWS limitation - there's only one CloudWatch role ARN setting per account per region.

```
┌─────────────────────────────────────────────────────────────┐
│                    AWS Account (preprod)                     │
│                                                              │
│   ┌─────────────────────────────────────────────────────┐   │
│   │         aws_api_gateway_account (SINGLETON)          │   │
│   │         cloudwatch_role_arn = "api-gateway-..."      │   │
│   └─────────────────────────────────────────────────────┘   │
│                            │                                 │
│              ┌─────────────┴─────────────┐                  │
│              ▼                           ▼                  │
│   ┌──────────────────┐        ┌──────────────────┐         │
│   │  convosim-api    │        │  future-api-xyz  │         │
│   │  (uses role ↑)   │        │  (uses role ↑)   │         │
│   └──────────────────┘        └──────────────────┘         │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

## IAM Role Configuration

| Attribute | Value |
|-----------|-------|
| **Role Name** | `api-gateway-cloudwatch-role` |
| **Trusted Service** | `apigateway.amazonaws.com` |
| **Attached Policy** | `arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs` |

### Why a Generic Name?

The role is named `api-gateway-cloudwatch-role` (not `convosim-api-cloudwatch-role`) because:
- It's shared by **all** API Gateways in the account
- The name reflects its account-wide scope
- Prevents confusion when additional APIs are deployed

## Terraform Implementation

The IAM role and account settings are defined at the **account level**, not in the API Gateway module:

```
terraform/accounts/preprod/shared-infrastructure/
├── api_gateway_account.tf    ← IAM role + aws_api_gateway_account
├── main.tf                   ← API Gateway module (depends on account settings)
└── ...

terraform/modules/api-gateway/
├── main.tf                   ← No IAM resources (decoupled)
├── cloudwatch.tf             ← Log groups only
└── ...
```

### Code Reference

**`terraform/accounts/preprod/shared-infrastructure/api_gateway_account.tf`:**

```hcl
module "api_gateway_cloudwatch_role" {
  source = "../../../modules/iam/role"

  name = "api-gateway-cloudwatch-role"

  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "apigateway.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  policy_arns = {
    cloudwatch_logs = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
  }
}

resource "aws_api_gateway_account" "this" {
  cloudwatch_role_arn = module.api_gateway_cloudwatch_role.role_arn
}
```

### Dependency Management

The API Gateway module must wait for the account settings to be configured:

```hcl
module "convosim_api_gateway" {
  source = "../../../modules/api-gateway"
  # ...

  depends_on = [aws_api_gateway_account.this]
}
```

## Implications

### Adding New API Gateways

When deploying additional API Gateways in the same account:

1. **Do NOT** create another `aws_api_gateway_account` resource - it already exists
2. **Do** add `depends_on = [aws_api_gateway_account.this]` to the new API module
3. The new API will automatically use the existing CloudWatch role

### Terraform State Conflicts

If another module attempts to manage `aws_api_gateway_account`, you'll get state conflicts:

```
Error: Resource already exists
  aws_api_gateway_account.this already exists in state
```

**Solution:** Only one Terraform configuration per account should manage `aws_api_gateway_account`.

## Troubleshooting

### CloudWatch Role ARN is Empty

If the CloudWatch role ARN appears empty in the AWS Console:

1. Check that `aws_api_gateway_account` was applied successfully
2. Verify the IAM role exists: `api-gateway-cloudwatch-role`
3. Re-apply the Terraform configuration

### Execution Logs Not Appearing

If execution logs aren't appearing in CloudWatch:

1. Verify `logging_level` is set to `INFO` or `ERROR` (not `OFF`)
2. Check that the IAM role has the correct policy attached
3. Ensure the API Gateway module has `depends_on` for the account settings

## Related Documentation

- [Conversation Simulator API Gateway Architecture](./conversation-simulator-api-gateway-architecture.md)
- [AWS Documentation: API Gateway CloudWatch Logging](https://docs.aws.amazon.com/apigateway/latest/developerguide/set-up-logging.html)
