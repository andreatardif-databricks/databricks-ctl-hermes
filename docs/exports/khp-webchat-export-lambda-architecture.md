# KHP Webchat Export Lambda Architecture

## Overview

This Lambda function exports 2025 Webchat conversation data for Kids Help Phone (KHP). It extracts data from MySQL, decrypts IP addresses using AES-256-CBC, and uploads a CSV to KHP's S3 bucket via cross-account access point.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    CTL ca-primary Account (347084598518)                    │
│                                                                             │
│  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐         │
│  │  Lambda (Go)    │───▶│  MySQL RDS      │    │ Secrets Manager │         │
│  │  khp-webchat-   │    │  (Platform DB)  │    │ - Encryption Key│         │
│  │  export         │◀───────────────────────────│ - DB Credentials│         │
│  └────────┬────────┘    └─────────────────┘    └─────────────────┘         │
│           │                                                                 │
│           │ Parallel decryption (goroutines)                               │
│           │ S3 PutObject (via access point)                                │
└───────────┼─────────────────────────────────────────────────────────────────┘
            │
            ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                      KHP AWS Account (580357164695)                         │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  S3 Access Point: khpctlap                                            │  │
│  │  └── ctl-webchat-2025-exports/khp_webchat_export_2025_YYYYMMDD.csv   │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Execution Flow

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Lambda Execution                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│   1. SECRETS          2. DATABASE           3. DECRYPT         4. UPLOAD   │
│   ┌─────────┐         ┌─────────┐         ┌─────────┐        ┌─────────┐   │
│   │  AWS    │         │  MySQL  │         │ AES-256 │        │   S3    │   │
│   │ Secrets │───────▶ │  Query  │───────▶ │   CBC   │──────▶ │ Access  │   │
│   │ Manager │         │         │         │(parallel│        │  Point  │   │
│   └─────────┘         └─────────┘         └─────────┘        └─────────┘   │
│                                                                             │
│   Fetch DB creds      ~4,000 rows         Goroutines        In-memory CSV  │
│   + encryption key    (2025 webchat)                        direct upload  │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Project Structure

```
lambdas/khp-webchat-export/
├── main.go                    # Lambda entry point
├── go.mod / go.sum            # Go 1.23 module
├── Dockerfile                 # Multi-stage build
│
└── internal/
    ├── config/                # Environment variable loading
    │   └── config.go
    │
    ├── secrets/               # AWS Secrets Manager client
    │   └── secrets.go
    │
    ├── database/              # MySQL connection + query
    │   ├── database.go
    │   └── database_test.go
    │
    ├── decrypt/               # AES-256-CBC decryption
    │   ├── decrypt.go
    │   └── decrypt_test.go
    │
    ├── parallel/              # Reusable goroutine utilities
    │   └── parallel.go
    │
    └── export/                # CSV generation + S3 upload
        ├── export.go
        └── export_test.go
```

---

## Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| `ENCRYPTION_SECRET_ARN` | Secrets Manager ARN for encryption key | Yes |
| `DB_SECRET_ARN` | Secrets Manager ARN for DB credentials | Yes |
| `S3_ACCESS_POINT_ARN` | S3 Access Point ARN for CSV upload | Yes |
| `DESTINATION_PREFIX` | S3 key prefix (e.g., `ctl-webchat-2025-exports/`) | No |
| `SECRETS_MANAGER_ENDPOINT` | VPC endpoint for Secrets Manager | Yes |
| `AWS_REGION` | AWS region (default: `ca-central-1`) | No |
| `LOG_LEVEL` | DEBUG, INFO, WARN, ERROR (default: `INFO`) | No |

---

## Configuration (Deployed Values)

| Setting | Value |
|---------|-------|
| Lambda Execution Role | `arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda` |
| S3 Access Point | `arn:aws:s3:ca-central-1:580357164695:accesspoint/khpctlap` |
| S3 Prefix | `ctl-webchat-2025-exports/` |
| Encryption Key ARN | `arn:aws:secretsmanager:ca-central-1:347084598518:secret:ca-prod/webchat-export-lambda/encryption-key-aFwoK2` |
| DB Credentials ARN | `arn:aws:secretsmanager:ca-central-1:347084598518:secret:ca-prod/webchat-export-lambda/db-credentials-I0WePd` |

---

## SQL Query

```sql
SELECT DISTINCT cp.conversation_id, cp.created_on AS start_time, a.ip_address
FROM actor a
JOIN conversation_participation cp ON cp.actor_id = a.id
WHERE a.type = 'Webchat' 
  AND cp.interaction = 'texter'
  AND cp.created_on BETWEEN '2025-01-01' AND '2026-01-01'
```

---

## CSV Output Format

| Column | Type | Description |
|--------|------|-------------|
| `conversation_id` | int | Unique conversation identifier |
| `start_time` | RFC3339 | Conversation start timestamp |
| `ip_address` | string | Decrypted IP address |

Example:
```csv
conversation_id,start_time,ip_address
12345,2025-01-15T10:30:00Z,192.168.1.100
```

---

## Decryption

Encrypted IP addresses use CTL's AES-256-CBC format:

```
aes256cbc#v0#{"iv":"<base64>","ct":"<base64>"}
```

The Go implementation:
1. Parses the JSON payload after the prefix
2. Base64 decodes IV and ciphertext
3. Decrypts using AES-256-CBC with hex-decoded key
4. Applies PKCS7 unpadding
5. Handles decryption in parallel using goroutines

---

## Security

| Layer | Control |
|-------|---------|
| **Secrets** | Retrieved from AWS Secrets Manager via VPC endpoint |
| **Network** | Lambda runs in private subnet with RDS access |
| **Database** | Read-only query, no write access |
| **S3 Delivery** | Cross-account via access point with server-side encryption |
| **Invocation** | Manual only via GitHub Actions workflow |
| **Audit** | CloudTrail + CloudWatch Logs |

---

## Development

### Run Integration Tests

```bash
cd lambdas/khp-webchat-export

TEST_DB_HOST="stage-db.ctlinternal.org" \
TEST_DB_PORT="3306" \
TEST_DB_NAME="ctl_from_prod" \
TEST_DB_USER="<user>" \
TEST_DB_PASSWORD="<password>" \
TEST_ENCRYPTION_KEY="<hex-key>" \
go test -v -run TestIntegration ./...
```

### Build Locally

```bash
cd lambdas/khp-webchat-export
go build -o bootstrap main.go
```

### Manual Invocation

```bash
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 \
  --profile ca-primary \
  response.json

cat response.json
```

---

## Workflows

| Workflow | Purpose | Trigger |
|----------|---------|---------|
| `export-khp-webchat-data.yml` | Build and push Docker image to ECR | On push to `lambdas/khp-webchat-export/**` |
| `invoke-khp-webchat-export.yml` | Invoke Lambda for export | Manual (workflow_dispatch) |

---

## Component Status

| Component | Status |
|-----------|--------|
| ECR Repository | ✅ Deployed |
| Lambda Function | ✅ Deployed |
| Go Implementation | ✅ Complete |
| S3 Access Point Integration | ✅ Complete |
| GHA Build Workflow | ✅ Active |
| GHA Invoke Workflow | ✅ Active |

---

## Reusable Patterns

This implementation demonstrates patterns that can be reused for other exports:

1. **Parallel Processing** - `internal/parallel/parallel.go` provides a generic `ForEach` function for concurrent processing
2. **In-Memory CSV to S3** - Generate CSV in memory and upload directly (no temp files)
3. **Cross-Account S3 via Access Points** - Secure cross-account delivery without bucket policies
4. **VPC Endpoint for Secrets Manager** - Access secrets from private subnets
5. **Structured Logging** - JSON logs with `log/slog` for CloudWatch

---
