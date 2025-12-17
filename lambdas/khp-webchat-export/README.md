# KHP Webchat Export Lambda

AWS Lambda function that extracts 2025 webchat conversation data from the Platform MySQL database, decrypts IP addresses, and exports results to CSV for Kids Help Phone (KHP).

## How It Works

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Lambda Execution                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│   1. SECRETS          2. DATABASE           3. DECRYPT         4. EXPORT   │
│   ┌─────────┐         ┌─────────┐         ┌─────────┐        ┌─────────┐   │
│   │  AWS    │         │  MySQL  │         │ AES-256 │        │   CSV   │   │
│   │ Secrets │───────▶ │  Query  │───────▶ │   CBC   │──────▶ │  File   │   │
│   │ Manager │         │         │         │         │        │         │   │
│   └─────────┘         └─────────┘         └─────────┘        └─────────┘   │
│                                                                             │
│   Fetch DB creds       4,187 rows          Parallel           S3 Upload    │
│   + encryption key                        goroutines         (pending)     │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Project Structure

```
khp-webchat-export/
├── main.go                    # Lambda entry point
├── go.mod / go.sum            # Go module definitions
├── Dockerfile                 # Container build (Go 1.22)
├── README.md
│
└── internal/                  # Internal packages (not exported)
    ├── config/                # Environment variable loading
    │   └── config.go
    │
    ├── secrets/               # AWS Secrets Manager client
    │   └── secrets.go
    │
    ├── database/              # MySQL connection + query
    │   ├── database.go
    │   └── database_test.go   # Integration test
    │
    ├── decrypt/               # AES-256-CBC decryption
    │   ├── decrypt.go
    │   └── decrypt_test.go    # Integration test
    │
    ├── parallel/              # Reusable goroutine utilities
    │   └── parallel.go
    │
    └── export/                # CSV generation
        ├── export.go
        └── export_test.go     # Full pipeline integration test
```

## Data Flow

1. **Fetch Secrets** - Retrieves DB credentials and encryption key from AWS Secrets Manager
2. **Query Database** - Executes SQL to fetch 2025 webchat conversations (conversation_id, created_on, encrypted ip_address)
3. **Decrypt IP Addresses** - Uses AES-256-CBC to decrypt each IP address in parallel
4. **Generate CSV** - Writes results with columns: `conversation_id`, `start_time`, `ip_address`
5. **Upload to S3** - *(Pending: awaiting KHP bucket details)*

## Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| `ENCRYPTION_SECRET_ARN` | Secrets Manager ARN for encryption key | Yes |
| `DB_SECRET_ARN` | Secrets Manager ARN for DB credentials | Yes |
| `DESTINATION_BUCKET` | S3 bucket for CSV output | Yes |
| `DESTINATION_PREFIX` | S3 key prefix (default: `ctl-exports/`) | No |
| `AWS_REGION` | AWS region (default: `ca-central-1`) | No |
| `LOG_LEVEL` | Logging level: DEBUG, INFO, WARN, ERROR | No |

## Development

### Run Unit Tests
```bash
cd lambdas/khp-webchat-export
go test ./... -v
```

### Run Integration Tests

Integration tests require environment variables for database and encryption key:

```bash
TEST_DB_HOST="<host>" \
TEST_DB_PORT="3306" \
TEST_DB_NAME="<database>" \
TEST_DB_USER="<username>" \
TEST_DB_PASSWORD="<password>" \
TEST_ENCRYPTION_KEY="<hex-key>" \
go test -v -run TestIntegration ./internal/export/
```

This runs the full pipeline: DB query → decrypt → save CSV locally.

### Build Docker Image
```bash
docker build -t khp-webchat-export:latest .
```

### Run Locally with Docker
```bash
docker run --rm \
  -e ENCRYPTION_SECRET_ARN="arn:aws:secretsmanager:..." \
  -e DB_SECRET_ARN="arn:aws:secretsmanager:..." \
  -e DESTINATION_BUCKET="test-bucket" \
  -e AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID}" \
  -e AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY}" \
  -e AWS_SESSION_TOKEN="${AWS_SESSION_TOKEN}" \
  -p 9000:8080 \
  khp-webchat-export:latest

# Invoke
curl -XPOST "http://localhost:9000/2015-03-31/functions/function/invocations" -d '{}'
```

## Deployment

Automated via GitHub Actions:
1. Push to `main` or create PR
2. Workflow builds Docker image and pushes to ECR
3. Lambda pulls latest image on next invocation

**Manual Invocation:**
```bash
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 \
  --profile ca-primary \
  response.json
```

## Query Logic

```sql
SELECT DISTINCT cp.conversation_id, cp.created_on, a.ip_address
FROM actor a
JOIN conversation_participation cp ON cp.actor_id = a.id
WHERE a.type = 'Webchat' 
  AND cp.interaction = 'texter'
  AND cp.created_on BETWEEN '2025-01-01' AND '2026-01-01'
```

## Decryption Format

Encrypted payloads use CTL's format:
```
aes256cbc#v0#{"iv":"<base64>","ct":"<base64>"}
```

The `decrypt.Decrypt()` function handles parsing, base64 decoding, and PKCS7 unpadding.

## Security

- **Network**: Runs in private VPC subnet with RDS access
- **Secrets**: Retrieved from AWS Secrets Manager (not hardcoded)
- **Permissions**: Read-only DB, read-only Secrets Manager, write-only S3
- **Encryption**: S3 server-side encryption enforced
- **Audit**: CloudWatch Logs + CloudTrail

## Pending

- [ ] S3 cross-account upload (awaiting KHP bucket details)

## Related

- [Architecture Design](../../docs/khp-webchat-export-lambda-architecture.md)
- [Jira Ticket](https://crisistextline.atlassian.net/browse/DATA-1622)
