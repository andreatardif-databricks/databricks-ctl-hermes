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
    participant GHA as GitHub Actions
    participant Lambda as Lambda
    participant SM as Secrets Manager
    participant RDS as MySQL
    participant S3 as KHP S3

    Op->>GHA: Trigger workflow (manual)
    GHA->>Lambda: Invoke via AWS CLI
    Lambda->>SM: Get encryption key
    Lambda->>RDS: Query webchat data (2025)
    RDS-->>Lambda: Encrypted rows
    Lambda->>Lambda: Decrypt IP addresses
    Lambda->>S3: Write CSV (cross-account)
    Lambda-->>GHA: Response + logs
    GHA-->>Op: Summary with status
```

---

## Component Summary

| Component | Source | Status |
|-----------|--------|--------|
| ECR Repository | `hermes/terraform/modules/ecr` | ✅ Deployed |
| Lambda Function | `hermes/terraform/modules/compute/lambda` | ✅ Deployed |
| Lambda Python Code | `lambdas/khp-webchat-export/app.py` | ✅ Implemented (placeholder) |
| Dockerfile | `lambdas/khp-webchat-export/Dockerfile` | ✅ Implemented |
| GHA Build Workflow | `.github/workflows/export-khp-webchat-data.yml` | ✅ Active |
| GHA Invoke Workflow | `.github/workflows/invoke-khp-webchat-export.yml` | ✅ Active |
| IAM Permissions | Via Lambda execution role | ✅ Configured |

**Implementation Status**: Core infrastructure deployed. Lambda code is placeholder pending KHP S3 bucket details and secret ARN confirmation.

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

## Implementation Strategy: 3 PRs (Single Repo)

All work completed in hermes repository across 3 merged PRs:

### PR #1: Lambda Code + GHA Build Workflow ✅ MERGED

**Branch**: `DATA-1621/khp-lambda-export-architecture`  
**Scope**: Lambda application code and build/push CI/CD

```
hermes/
├── lambdas/
│   └── khp-webchat-export/
│       ├── Dockerfile              # Python 3.11 container
│       ├── requirements.txt        # pymysql, pycryptodome, boto3
│       ├── app.py                  # Lambda handler (placeholder)
│       └── README.md
│
└── .github/workflows/
    └── export-khp-webchat-data.yml # Build and push to ECR
```

**Completed:**
- ✅ Docker image builds locally
- ✅ GHA workflow builds and pushes to ECR on main branch
- ✅ Lambda function auto-updates with latest image

---

### PR #2: Terraform Infrastructure ✅ MERGED

**Branch**: `DATA-1621/khp-export-terraform`  
**Scope**: ECR, Lambda, IAM using existing modules

**Deployed Resources:**
- ✅ ECR repository: `hermes-ca-primary-khp-webchat-export`
- ✅ Lambda function: `hermes-ca-primary-khp-webchat-export`
- ✅ IAM execution role with Secrets Manager, RDS, and S3 permissions
- ✅ VPC configuration for RDS access

**Terraform Implementation:**
```hcl
module "khp_export_ecr" {
  source          = "../../modules/ecr"
  project_name    = "hermes"
  environment     = "ca-primary"
  repository_name = "khp-webchat-export"
}

module "khp_export_lambda" {
  source        = "../../modules/compute/lambda"
  project_name  = "hermes"
  environment   = "ca-primary"
  ecr_image_uri = "${module.khp_export_ecr.repository_url}:latest"
  
  lambda_environment_variables = {
    # Pending final secret ARNs and KHP S3 details
  }
}
```

---

### PR #3: GHA Lambda Invocation Workflow ✅ READY

**Branch**: `DATA-1621/khp-lambda-invoke-workflow` (current)  
**Scope**: Manual Lambda trigger workflow

```
hermes/
└── .github/workflows/
    └── invoke-khp-webchat-export.yml  # Manual Lambda invocation
```

**Features:**
- ✅ Manual trigger only (`workflow_dispatch`) - no automated runs
- ✅ Dry run mode - optional parameter for testing without S3 writes
- ✅ OIDC authentication - reuses existing `ca-primary` GitHub environment
- ✅ Rich output - displays Lambda response and execution logs in GitHub Summary
- ✅ Error handling - fails workflow if Lambda returns errorMessage
- ✅ Audit trail - shows trigger user via `@github.actor`

**Usage:**
```bash
# Via GitHub UI:
Actions → Invoke KHP Webchat Export Lambda → Run workflow → Select branch

# Can test from any branch before merging
```

**Implementation Details:**
```yaml
# Invokes Lambda with AWS CLI
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --payload '{"dry_run": false}' \
  --log-type Tail \
  response.json

# Captures and displays logs
# Fails on Lambda error via jq error detection
```

---

## Lambda Invocation Methods

### Method 1: GitHub Actions Workflow (Recommended)

Use the manual invocation workflow for controlled, auditable execution:

1. Navigate to **Actions** → **Invoke KHP Webchat Export Lambda**
2. Click **Run workflow**
3. Select branch (can test from feature branches)
4. Check **Dry run** for testing (optional)
5. Click **Run workflow** button

**Advantages:**
- ✅ Audit trail in GitHub Actions logs
- ✅ Rich output with Lambda logs and response
- ✅ Error handling with clear failure messages
- ✅ OIDC authentication (no long-lived credentials)
- ✅ Shows who triggered the export

**Workflow file:** `.github/workflows/invoke-khp-webchat-export.yml`

---

### Method 2: AWS CLI (Local/Manual)

For ad-hoc testing or when GitHub Actions is unavailable:

```bash
# Basic invocation
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 \
  --profile ca-primary \
  response.json

# With dry run
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --payload '{"dry_run": true}' \
  --cli-binary-format raw-in-base64-out \
  --region ca-central-1 \
  --profile ca-primary \
  response.json

# View logs
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --log-type Tail \
  --query 'LogResult' \
  --output text \
  --region ca-central-1 \
  --profile ca-primary \
  response.json | base64 --decode
```

**Requirements:**
- AWS CLI configured with ca-primary profile
- IAM permissions: `lambda:InvokeFunction`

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
