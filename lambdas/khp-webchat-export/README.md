# KHP Webchat Export Lambda

## Overview

AWS Lambda function that extracts 2025 webchat conversation data from MySQL, decrypts IP addresses using AES-256-CBC, and exports results to CSV in Kids Help Phone's (KHP) S3 bucket.

## Architecture

- **Runtime**: Python 3.12
- **Deployment**: Docker container via ECR
- **Trigger**: Manual invocation only (no schedule or public endpoint)
- **VPC**: Runs in private subnet with RDS access

## Environment Variables

| Variable | Description | Example | Required |
|----------|-------------|---------|----------|
| `ENCRYPTION_SECRET_ARN` | Secrets Manager ARN for encryption key | `arn:aws:secretsmanager:...` | Yes |
| `DB_SECRET_ARN` | Secrets Manager ARN for DB credentials | `arn:aws:secretsmanager:...` | Yes |
| `DESTINATION_BUCKET` | KHP S3 bucket name | `khp-ctl-exports` | Yes |
| `DESTINATION_PREFIX` | S3 key prefix | `ctl-exports/` | Yes |
| `LOG_LEVEL` | Logging verbosity | `INFO` | No (default: INFO) |

## Development

### Local Testing

Build the Docker image:
```bash
cd lambdas/khp-webchat-export
docker build -t khp-webchat-export:latest .
```

Run locally (requires AWS credentials):
```bash
docker run --rm \
  -e ENCRYPTION_SECRET_ARN="arn:aws:secretsmanager:..." \
  -e DB_SECRET_ARN="arn:aws:secretsmanager:..." \
  -e DESTINATION_BUCKET="test-bucket" \
  -e DESTINATION_PREFIX="test/" \
  -e AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID}" \
  -e AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY}" \
  -e AWS_SESSION_TOKEN="${AWS_SESSION_TOKEN}" \
  -p 9000:8080 \
  khp-webchat-export:latest
```

Invoke the function:
```bash
curl -XPOST "http://localhost:9000/2015-03-31/functions/function/invocations" -d '{}'
```

### Deployment

Deployment is automated via GitHub Actions (`.github/workflows/export-khp-webchat-data.yml`):

1. Push changes to `main` branch or create PR
2. Workflow builds Docker image and pushes to ECR
3. Lambda automatically pulls latest image on next invocation

### Manual Invocation (Production)

```bash
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 \
  --profile ca-primary \
  response.json

cat response.json
```

## Query Logic

Extracts webchat conversations from 2025:
```sql
SELECT DISTINCT 
    cp.conversation_id,
    cp.created_on AS start_time,
    a.ip_address
FROM actor a
JOIN conversation_participation cp ON cp.actor_id = a.id
WHERE a.type = 'Webchat' 
  AND cp.interaction = 'texter'
  AND cp.created_on BETWEEN '2025-01-01' AND '2026-01-01'
```

## Decryption

IP addresses are encrypted using CTL's AES-256-CBC format:
- Prefix: `aes256cbc#v0#`
- Payload: JSON with `iv` and `ct` (ciphertext) in base64

Decryption key is fetched from AWS Secrets Manager.

## Security

- **Network**: Private subnet only, no internet access
- **Permissions**: Read-only database access, read-only Secrets Manager access, write-only S3 cross-account access
- **Encryption**: S3 server-side encryption enforced
- **Audit**: All invocations logged to CloudWatch, S3 writes logged in CloudTrail

## Output

CSV file with columns:
- `conversation_id`: Unique conversation identifier
- `start_time`: Conversation start timestamp (UTC)
- `ip_address`: Decrypted IP address

Example:
```csv
conversation_id,start_time,ip_address
123456,2025-01-15 14:30:00,192.168.1.1
789012,2025-02-20 09:15:30,10.0.0.5
```

## Monitoring

- **CloudWatch Logs**: `/aws/lambda/hermes-ca-primary-khp-webchat-export`
- **Metrics**: Invocations, errors, duration
- **Alerts**: TBD (configure in Datadog)

## Related Documentation

- [Architecture Design](../../docs/khp-webchat-export-lambda-architecture.md)
- [Jira Ticket](https://crisistextline.atlassian.net/browse/DATA-1622)
