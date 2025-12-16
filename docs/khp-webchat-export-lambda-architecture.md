# KHP Webchat Export Lambda Architecture

## Executive Summary

Kids Help Phone (KHP) has requested a CSV export of 2025 Webchat conversations containing Conversation ID, Start Timestamp, and decrypted IP Address for their Board presentation. This document describes the secure Lambda-based architecture that enables controlled, auditable data extraction with cross-account S3 delivery.

**Key Simplification**: We reuse existing Hermes modules (`terraform/modules/ecr`, `terraform/modules/compute/lambda`) and the proven `lambda-build-push.yml` GitHub Actions workflow pattern. This reduces new code to ~200 lines of Terraform config and ~150 lines of Python.

---

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────────────────┐
│                    CTL ca-primary Account (347084598518)                   │
│                                                                            │
│  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
│  │  Lambda         │───▶│  MySQL RDS      │    │ Secrets Manager │        │
│  │  khp-webchat-   │    │  (Platform DB)  │    │ (existing keys) │        │
│  │  export         │◀───────────────────────────│                 │        │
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

---

## Why This Design is Simple & Secure

| Principle | Implementation |
|-----------|----------------|
| **Reuse existing modules** | Hermes has `terraform/modules/ecr` and `terraform/modules/compute/lambda` - we use both |
| **Reuse existing workflows** | Clone `lambda-build-push.yml` pattern already working for chimera-cdc-reader |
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

## Component Summary

| Component | Source | New Code Required |
|-----------|--------|-------------------|
| ECR Repository | `hermes/terraform/modules/ecr` | ~20 lines config |
| Lambda Function | `hermes/terraform/modules/compute/lambda` | ~50 lines config |
| Lambda Python Code | New file | ~150 lines |
| Dockerfile | Clone from chimera-cdc-reader | ~15 lines |
| GHA Workflow | Clone from `lambda-build-push.yml` | ~30 lines (paths only) |
| IAM Cross-account | Inline in lambda module | ~30 lines |

**Total new code: ~300 lines** (vs ~1000+ if building from scratch)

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
| DB Credentials Location | Where are MySQL credentials stored? How should Lambda access them? | ⚠️ **TBD** |
| VPC/Subnet IDs | Which VPC and subnets should Lambda use for RDS access? | ⚠️ **TBD** |
| Security Group | Which SG allows Lambda → RDS connectivity? | ⚠️ **TBD** |

### From KHP (External)

| Item | Description | Status |
|------|-------------|--------|
| AWS Account ID | For cross-account S3 policy | ⏳ Pending |
| S3 Bucket Name | Destination for CSV | ⏳ Pending |
| S3 Prefix | Key prefix (e.g., `ctl-exports/`) | ⏳ Pending |

---

## Implementation Strategy: 2 PRs (Single Repo)

Since all work is in hermes, we consolidate to **2 PRs** instead of 4:

### PR #1: Lambda Code + GHA Workflow

**Branch**: `DATA-1621/khp-lambda-export-architecture` (current)  
**Scope**: Lambda application code and CI/CD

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
```sql
SELECT DISTINCT cp.conversation_id, cp.created_on AS start_time, a.ip_address
FROM actor a
JOIN conversation_participation cp ON cp.actor_id = a.id
WHERE a.type = 'Webchat' 
  AND cp.interaction = 'texter'
  AND cp.created_on BETWEEN '2025-01-01' AND '2026-01-01'
```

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
