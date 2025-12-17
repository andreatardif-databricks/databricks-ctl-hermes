# KHP Webchat Export Lambda Architecture

## Executive Summary

Kids Help Phone (KHP) has requested a CSV export of 2025 Webchat conversations containing Conversation ID, Start Timestamp, and decrypted IP Address for their Board presentation. This document describes the secure Lambda-based architecture that enables controlled, auditable data extraction with cross-account S3 delivery.

**Key Simplification**: We reuse existing Hermes modules (`terraform/modules/ecr`, `terraform/modules/compute/lambda`) and the proven `lambda-build-push.yml` GitHub Actions workflow pattern. This reduces new code to ~200 lines of Terraform config and ~150 lines of Python.

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    CTL ca-primary Account (347084598518)                    │
│                                                                             │
│  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐         │
│  │  Lambda (Go)    │───▶│  MySQL RDS      │    │ Secrets Manager │         │
│  │  khp-webchat-   │    │  (Platform DB)  │    │ (existing keys) │         │
│  │  export         │◀───────────────────────────│                 │         │
│  └────────┬────────┘    └─────────────────┘    └─────────────────┘         │
│           │                                                                 │
│           │ Parallel decryption (10 goroutines)                            │
│           │ S3 PutObject (cross-account)                                   │
└───────────┼─────────────────────────────────────────────────────────────────┘
            │
            ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                         KHP AWS Account (TBD)                               │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  S3 Bucket (SSE-S3)  └── ctl-exports/khp_webchat_export_2025.csv      │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Lambda Execution Flow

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
│   Fetch DB creds       ~96,000 rows        Parallel           S3 Upload    │
│   + encryption key                        goroutines         (pending)     │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Why This Design is Simple & Secure

| Principle | Implementation |
|-----------|----------------|
| **Go for performance** | Compiled binary with parallel decryption using goroutines (10 workers) |
| **Reuse existing modules** | Hermes has `terraform/modules/ecr` and `terraform/modules/compute/lambda` - we use both |
| **Reuse existing workflows** | Uses `export-khp-webchat-data.yml` pattern for Docker-based Lambda builds |
| **Leverage existing secrets** | Assumes encryption key and DB credentials exist in ca-primary (⚠️ **TBD - confirm with INFRA**) |
| **No VPC complexity** | Lambda uses existing VPC/subnets where RDS is accessible |
| **Minimal IAM** | Only 3 permissions: Secrets read, RDS connect, S3 cross-account write |
| **Single repo** | All code in hermes (Lambda code, Terraform, GHA workflow) |

---

## Data Flow

```mermaid
sequenceDiagram
    participant Op as Operator
    participant Lambda as Lambda
    participant SM as Secrets Manager
    participant RDS as MySQL
    participant S3 as KHP S3

    Op->>Lambda: Manual invoke
    Lambda->>SM: Get encryption key
    Lambda->>RDS: Query webchat data (2025)
    RDS-->>Lambda: Encrypted rows
    Lambda->>Lambda: Decrypt IP addresses
    Lambda->>S3: Write CSV (cross-account)
    Lambda-->>Op: Success
```

---

## Go Project Structure

```
lambdas/khp-webchat-export/
├── main.go                    # Lambda entry point
├── go.mod / go.sum            # Go module definitions
├── Dockerfile                 # Multi-stage build (Go 1.22)
├── README.md
│
└── internal/                  # Internal packages (not exported)
    ├── config/                # Environment variable loading
    ├── secrets/               # AWS Secrets Manager client
    ├── database/              # MySQL connection + query
    ├── decrypt/               # AES-256-CBC decryption
    ├── parallel/              # Goroutine worker pool
    └── export/                # CSV generation + S3 upload
```

---

## Existing Resources We Leverage

### 1. Secrets Manager (⚠️ Assumption - Confirm with INFRA)
We assume the following secrets exist in ca-primary Secrets Manager:

| Secret | Purpose | Status |
|--------|---------|--------|
| Encryption Key | AES-256 key for decrypting `ip_address` | ⚠️ **TBD - confirm location/ARN** |
| DB Credentials | MySQL connection string (host, user, password) | ⚠️ **TBD - confirm if in SM or elsewhere** |

**Action Required**: Discuss with INFRA team to confirm:
1. Where encryption keys are stored (Secrets Manager? Parameter Store? App config?)
2. Where DB credentials are stored and how Lambda should access them
3. Exact secret ARNs/names to reference

### 2. VPC & Networking (Already Exists)
ca-primary already has:
- Private subnets with RDS access
- Security groups for database connectivity
- VPC endpoints for Secrets Manager and S3

### 3. GitHub Actions OIDC (Already Exists)
Hermes already has OIDC configured for AWS access - we just add a new environment.

---

## Security Model

| Layer | Control |
|-------|---------|
| **Secrets** | Lambda reads from Secrets Manager (⚠️ **TBD - confirm with INFRA**) |
| **Network** | Lambda runs in private subnet, no internet egress needed |
| **Database** | Read-only query, no write access |
| **S3 Delivery** | Cross-account with server-side encryption required |
| **Invocation** | Manual only (no schedule, no public endpoint) |
| **Audit** | CloudTrail + CloudWatch Logs |

---

## Open Items

### From INFRA Team (Internal)

| Item | Description | Status |
|------|-------------|--------|
| Encryption Key Location | Where is the AES-256 encryption key stored? (SM ARN?) | ⚠️ **TBD** |

### PR #1: Lambda Code + GHA Workflow

**Branch**: `DATA-1622/update-khp-export-lambda`  
**Scope**: Go Lambda implementation with parallel decryption

```
hermes/
├── lambdas/
│   └── khp-webchat-export/
│       ├── main.go                 # Lambda entry point
│       ├── go.mod / go.sum         # Go dependencies
│       ├── Dockerfile              # Multi-stage Go build
│       ├── README.md
│       └── internal/
│           ├── config/             # Environment config
│           ├── secrets/            # AWS Secrets Manager client
│           ├── database/           # MySQL query logic
│           ├── decrypt/            # AES-256-CBC decryption
│           ├── parallel/           # Goroutine worker pool (10 workers)
│           └── export/             # CSV generation + S3 upload
│
└── .github/workflows/
    └── export-khp-webchat-data.yml # Already exists, Docker-based
```

**Acceptance Criteria:**
- [x] Docker image builds locally (Go 1.22 multi-stage)
- [ ] Unit tests pass (`go test ./...`)
- [ ] Integration tests pass (with test DB credentials)
- [x] GHA workflow triggers on path changes
- [ ] Parallel decryption handles ~4,200 rows efficientlyD

```
hermes/
├── lambdas/
│   └── khp-webchat-export/
│       ├── Dockerfile              # Clone from chimera-cdc-reader
│       ├── requirements.txt        # pymysql, pycryptodome, boto3
│       ├── app.py                  # Lambda handler (~150 lines)
│       └── README.md
│
└── .github/workflows/
    └── khp-webchat-export.yml      # Clone lambda-build-push.yml, change paths
```

**Acceptance Criteria:**
- [ ] Docker image builds locally
- [ ] Unit tests pass (mocked AWS)
- [ ] GHA workflow triggers on path changes

---

### PR #2: Terraform Infrastructure

**Branch**: `DATA-1621/khp-export-terraform`  
**Scope**: ECR, Lambda, IAM using existing modules

```
hermes/terraform/
├── accounts/
│   └── ca-primary/                 # NEW account config
│       ├── main.tf                 # ECR + Lambda module calls
│       ├── variables.tf
│       ├── outputs.tf
│       └── providers.tf
```

**Key Terraform (reusing modules):**
```hcl
# ECR - reuse existing module
module "khp_export_ecr" {
  source          = "../../modules/ecr"
  project_name    = "hermes"
  environment     = "ca-primary"
  repository_name = "khp-webchat-export"
  common_tags     = var.common_tags
}

# Lambda - reuse existing module  
module "khp_export_lambda" {
  source        = "../../modules/compute/lambda"
  project_name  = "hermes"
  environment   = "ca-primary"
  ecr_image_uri = "${module.khp_export_ecr.repository_url}:latest"
  
  lambda_environment_variables = {
    # ⚠️ TBD: Confirm actual ARNs with INFRA team
    ENCRYPTION_SECRET_ARN = "arn:aws:secretsmanager:ca-central-1:347084598518:secret:TBD"
    DB_SECRET_ARN         = "arn:aws:secretsmanager:ca-central-1:347084598518:secret:TBD"
    DESTINATION_BUCKET    = var.khp_s3_bucket
    DESTINATION_PREFIX    = var.khp_s3_prefix
  }
  
  # Cross-account S3 write (added to existing module)
  s3_cross_account_bucket_arn = "arn:aws:s3:::${var.khp_s3_bucket}"
}
```

**Acceptance Criteria:**
- [ ] ECR repository created
- [ ] Lambda function deployed
- [ ] Can invoke Lambda manually
- [ ] CSV appears in KHP S3 bucket

---

## Appendix

### SQL Query
### Decryption Format

Encrypted IP addresses use CTL's AES-256-CBC format:
```
aes256cbc#v0#{"iv":"<base64>","ct":"<base64>"}
```

The Go implementation:
- Parses the JSON payload
- Base64 decodes IV and ciphertext
- Decrypts using AES-256-CBC
- Applies PKCS7 unpadding
- Handles decryption in parallel using 10 goroutines
### Decryption (from existing script)
```python
def decrypt(payload: str, key: str) -> str:
    if not payload or not payload.startswith("aes256cbc#v0#"):
        return payload or ""
    data = json.loads(payload[13:])
    cipher = AES.new(bytes.fromhex(key), AES.MODE_CBC, base64.b64decode(data["iv"]))
    return unpad(cipher.decrypt(base64.b64decode(data["ct"])), 16).decode()
```

### Manual Invocation
```bash
aws lambda invoke --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 --profile ca-primary response.json
```

---
