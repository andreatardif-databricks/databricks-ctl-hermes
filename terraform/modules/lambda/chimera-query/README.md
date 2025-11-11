# Chimera Database Query Lambda Module

This Terraform module creates an AWS Lambda function that queries the Chimera database (in preprod/chimera-dev account) and logs the results to CloudWatch Logs.

## Features

- ✅ Cross-account database access using IAM role assumption
- ✅ RDS IAM authentication (no passwords stored)
- ✅ VPC-enabled Lambda with Transit Gateway routing
- ✅ Automatic CloudWatch Logs integration
- ✅ Configurable retention and timeout
- ✅ Security group with least-privilege access

## Architecture

```
Lambda Function (data-sandbox)
    ↓
Assume Cross-Account Role
    ↓
Generate RDS IAM Auth Token
    ↓
Connect via TGW → Chimera DB (preprod)
    ↓
Query affiliate table
    ↓
Log results to CloudWatch Logs
```

## Prerequisites

1. **Network Connectivity**: Lambda must run in subnets with routes to Chimera via Transit Gateway
2. **Cross-Account Role**: IAM role in Chimera account with RDS access permissions
3. **External ID**: Shared secret for cross-account role assumption

## Usage

```hcl
module "chimera_query_lambda" {
  source = "../../../modules/lambda/chimera-query"

  function_name = "hermes-data-sandbox-chimera-query"

  # VPC Configuration
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnet_ids

  # Database Configuration
  db_host = "shared-chimera-dev-backend-1.cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
  db_port = 5432
  db_name = "chimera_backend"
  db_user = "chimera_data_eng_ro"

  # Cross-Account Access
  cross_account_role_arn = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
  external_id            = "hermes-sandbox-chimera-access"

  # Lambda Configuration
  runtime         = "python3.11"
  timeout         = 60
  memory_size     = 256
  log_retention_days = 7

  common_tags = {
    Environment = "data-sandbox"
    Purpose     = "chimera-database-query"
  }
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| function_name | Name of the Lambda function | string | - | yes |
| vpc_id | VPC ID where Lambda will run | string | - | yes |
| subnet_ids | List of subnet IDs for Lambda | list(string) | - | yes |
| security_group_ids | List of security group IDs | list(string) | [] | no |
| db_host | Chimera database hostname | string | - | yes |
| db_port | Chimera database port | number | 5432 | no |
| db_name | Chimera database name | string | - | yes |
| db_user | Chimera database user | string | - | yes |
| cross_account_role_arn | ARN of cross-account role | string | - | yes |
| external_id | External ID for role assumption | string | - | yes |
| runtime | Lambda runtime version | string | python3.11 | no |
| timeout | Lambda timeout in seconds | number | 60 | no |
| memory_size | Lambda memory size in MB | number | 256 | no |
| log_retention_days | CloudWatch Logs retention | number | 7 | no |
| common_tags | Common tags for resources | map(string) | {} | no |

## Outputs

| Name | Description |
|------|-------------|
| lambda_function_arn | ARN of the Lambda function |
| lambda_function_name | Name of the Lambda function |
| lambda_role_arn | ARN of the Lambda execution role |
| lambda_security_group_id | ID of the Lambda security group |
| log_group_name | Name of the CloudWatch Log Group |
| invoke_command | AWS CLI command to invoke the Lambda |

## Lambda Function Details

### What it Queries

The Lambda function queries the `affiliate` table in the Chimera database:

```sql
SELECT id, name, created_at, updated_at
FROM affiliate
ORDER BY id
LIMIT 10;
```

### Logging

All query results are logged to CloudWatch Logs:
- Connection details (host, database, user)
- Query execution
- Row-by-row results (first 10 rows)
- Error messages (if any)

### Dependencies

- **boto3**: AWS SDK for Python (for STS, RDS API)
- **psycopg2-binary**: PostgreSQL database adapter

## Testing

### Invoke via AWS CLI

```bash
# Invoke the Lambda function
aws lambda invoke \
  --function-name hermes-data-sandbox-chimera-query \
  --region us-east-1 \
  --log-type Tail \
  response.json

# View the response
cat response.json

# View CloudWatch Logs
aws logs tail /aws/lambda/hermes-data-sandbox-chimera-query --follow
```

### Expected Output

CloudWatch Logs will show:
```
=== Lambda function started ===
Assuming role: arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro
Successfully assumed cross-account role
Generating RDS auth token for chimera_data_eng_ro@shared-chimera-dev-backend-1...
Successfully generated RDS auth token
Connecting to database: chimera_backend at shared-chimera-dev-backend-1:5432
Successfully connected to database
Executing query: SELECT id, name, created_at, updated_at FROM affiliate ORDER BY id LIMIT 10;
Query returned 10 rows
Row 1: {"id": 1, "name": "...", "created_at": "...", "updated_at": "..."}
Row 2: ...
=== Lambda function completed successfully ===
```

## Security Considerations

1. **No Passwords**: Uses RDS IAM authentication (temporary tokens)
2. **External ID**: Required for cross-account role assumption
3. **VPC Isolation**: Lambda runs in private subnets
4. **Least Privilege**: Security group allows only necessary outbound traffic
5. **Log Retention**: Configurable CloudWatch Logs retention
6. **Read-Only**: Uses `chimera_data_eng_ro` user (read-only access)

## Troubleshooting

### Lambda Times Out

- Increase `timeout` variable (default: 60 seconds)
- Check VPC subnet routes to Transit Gateway
- Verify security group allows outbound to Chimera

### Authentication Errors

- Verify `cross_account_role_arn` is correct
- Ensure `external_id` matches cross-account role trust policy
- Check Lambda IAM role has `sts:AssumeRole` permission

### Connection Errors

- Verify database endpoint is correct
- Check Transit Gateway routing
- Ensure security group allows outbound to 10.23.0.0/16:5432

## Future Enhancements

- Support for custom SQL queries via event parameters
- Result pagination for large datasets
- S3 export of query results
- SNS notifications on query failures
- Scheduled execution via EventBridge

## License

Internal use only - CrisisTextLine
