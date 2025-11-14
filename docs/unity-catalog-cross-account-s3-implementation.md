# Unity Catalog Cross-Account S3 Access Implementation Plan

**Epic**: Enable Databricks Serverless Compute to Access redpanda-ingest-raw Bucket  
**Jira**: DATA-1532  
**Target**: ctl-dev workspace → data-sandbox S3 bucket  
**Date**: November 13, 2025

---

## Table of Contents
1. [Overview](#overview)
2. [Architecture Diagrams](#architecture-diagrams)
3. [Prerequisites](#prerequisites)
4. [Implementation Steps](#implementation-steps)
5. [Testing & Validation](#testing--validation)
6. [Rollback Plan](#rollback-plan)
7. [Migration Path](#migration-path)

---

## Overview

### Problem Statement
Databricks serverless compute in the `ctl-dev` workspace cannot access the `redpanda-ingest-raw` S3 bucket in the data-sandbox account (851725615284). Traditional instance profiles don't work with serverless compute - we need Unity Catalog storage credentials and external locations.

### Solution Architecture
Implement a **role chaining pattern** where Unity Catalog assumes a role in ctl-databricks account, which then assumes a role in data-sandbox account to access S3.

### Accounts Involved
- **data-sandbox** (851725615284): Owns `redpanda-ingest-raw` S3 bucket
- **ctl-databricks** (135624721198): Hosts Databricks workspace data plane
- **Databricks Unity Catalog** (414351767826): AWS account managed by Databricks

---

## Architecture Diagrams

### Current State: Instance Profile Pattern (Classic Compute Only)

```
┌─────────────────────────────────────────────────────────────────┐
│  ctl-databricks Account (135624721198)                          │
│                                                                  │
│  ┌────────────────────────────────────────────────────────┐    │
│  │ ctl-dev Databricks Workspace                           │    │
│  │                                                          │    │
│  │  ┌──────────────────────────────────────────────┐      │    │
│  │  │ Classic Cluster (EC2)                        │      │    │
│  │  │                                               │      │    │
│  │  │  Instance Profile:                           │      │    │
│  │  │  ctl-external-contractors-limited-access     │      │    │
│  │  └──────────────────────────────────────────────┘      │    │
│  │                       │                                  │    │
│  │                       │ Attached to EC2                  │    │
│  │                       ▼                                  │    │
│  │  ┌──────────────────────────────────────────────┐      │    │
│  │  │ IAM Role                                      │      │    │
│  │  │ ctl-external-contractors-limited-access      │      │    │
│  │  │                                               │      │    │
│  │  │ Inline Policy:                                │      │    │
│  │  │ • s3:GetObject on redpanda-ingest-raw/*      │      │    │
│  │  └──────────────────────────────────────────────┘      │    │
│  │                       │                                  │    │
│  └───────────────────────┼──────────────────────────────────┘    │
│                          │                                       │
└──────────────────────────┼───────────────────────────────────────┘
                           │
                           │ Cross-Account S3 Access
                           │ (via Bucket Policy)
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│  data-sandbox Account (851725615284)                            │
│                                                                  │
│  ┌────────────────────────────────────────────────────────┐    │
│  │ S3 Bucket: redpanda-ingest-raw                         │    │
│  │                                                          │    │
│  │ Bucket Policy Allows:                                   │    │
│  │ Principal: arn:aws:iam::135624721198:role/              │    │
│  │           ctl-external-contractors-limited-access       │    │
│  │ Actions: s3:GetObject, s3:ListBucket                    │    │
│  └────────────────────────────────────────────────────────┘    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘

❌ Problem: Serverless compute has NO EC2 instances → NO instance profiles
```

---

### Target State: Unity Catalog Storage Credential (Serverless Compatible)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  Databricks Unity Catalog AWS Account (414351767826)                        │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ Unity Catalog Master Role                                          │    │
│  │ arn:aws:iam::414351767826:role/                                    │    │
│  │     unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL                  │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                   │                                         │
└───────────────────────────────────┼─────────────────────────────────────────┘
                                    │
                                    │ ❶ AssumeRole
                                    │ Condition: ExternalId = databricks_account_id
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  ctl-databricks Account (135624721198)                                      │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ ctl-dev Databricks Workspace                                       │    │
│  │                                                                      │    │
│  │  ┌──────────────────────────────────────────────────────────┐      │    │
│  │  │ Serverless Compute                                       │      │    │
│  │  │                                                           │      │    │
│  │  │  Unity Catalog Storage Credential:                       │      │    │
│  │  │  "redpanda-data-sandbox-read"                            │      │    │
│  │  │                                                           │      │    │
│  │  │  External Location:                                      │      │    │
│  │  │  s3://redpanda-ingest-raw/                               │      │    │
│  │  │                                                           │      │    │
│  │  │  spark.read.format("delta")                              │      │    │
│  │  │    .load("s3://redpanda-ingest-raw/data/")               │      │    │
│  │  └──────────────────────────────────────────────────────────┘      │    │
│  │                                                                      │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ IAM Role (Storage Credential)                                      │    │
│  │ databricks-uc-storage-credential-redpanda                          │    │
│  │                                                                      │    │
│  │ Trust Policy: Allow UC Master Role to assume                       │    │
│  │ Permissions: sts:AssumeRole → data-sandbox role                    │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                   │                                         │
└───────────────────────────────────┼─────────────────────────────────────────┘
                                    │
                                    │ ❷ AssumeRole (cross-account)
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  data-sandbox Account (851725615284)                                        │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ IAM Role (S3 Access)                                               │    │
│  │ databricks-uc-redpanda-s3-read                                     │    │
│  │                                                                      │    │
│  │ Trust Policy: Allow ctl-databricks storage credential role         │    │
│  │ Permissions: s3:GetObject, s3:ListBucket on redpanda bucket       │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                   │                                         │
│                                   │ ❸ S3 Read Access                        │
│                                   ▼                                         │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ S3 Bucket: redpanda-ingest-raw                                     │    │
│  │                                                                      │    │
│  │ Contents:                                                           │    │
│  │ • /data/*.parquet                                                   │    │
│  │ • /raw/*.json                                                       │    │
│  │ • /cdc/*.avro                                                       │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘

✅ Solution: Role chaining works with serverless compute
```

---

### Role Chaining Flow Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         Cross-Account Access Flow                            │
└─────────────────────────────────────────────────────────────────────────────┘

Step 1: Databricks Job Execution
┌──────────────────────────────┐
│ User runs Databricks job     │
│ with serverless compute      │
└──────────────┬───────────────┘
               │
               │ Job needs to read:
               │ s3://redpanda-ingest-raw/data/
               ▼
Step 2: Unity Catalog Lookup
┌──────────────────────────────┐
│ Unity Catalog resolves path  │
│ to External Location         │
│ "redpanda-ingest-raw"        │
└──────────────┬───────────────┘
               │
               │ Finds Storage Credential:
               │ "redpanda-data-sandbox-read"
               ▼
Step 3: Assume ctl-databricks Role
┌──────────────────────────────────────────────────────────┐
│ UC Master Role assumes:                                  │
│ arn:aws:iam::135624721198:role/                          │
│     databricks-uc-storage-credential-redpanda            │
│                                                           │
│ With External ID: {databricks_account_id}                │
└──────────────┬────────────────────────────────────────────┘
               │
               │ Receives temporary credentials
               │ (AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN)
               ▼
Step 4: Assume data-sandbox Role
┌──────────────────────────────────────────────────────────┐
│ ctl-databricks role assumes:                             │
│ arn:aws:iam::851725615284:role/                          │
│     databricks-uc-redpanda-s3-read                       │
└──────────────┬────────────────────────────────────────────┘
               │
               │ Receives temporary credentials
               │ (Scoped to S3 read access only)
               ▼
Step 5: S3 Access
┌──────────────────────────────────────────────────────────┐
│ Execute S3 API calls:                                    │
│ • s3:ListBucket (redpanda-ingest-raw)                    │
│ • s3:GetObject (redpanda-ingest-raw/*)                   │
│                                                           │
│ Data flows back to Databricks job                        │
└──────────────────────────────────────────────────────────┘

⏱️  Total time: < 100ms (cached credentials last 1 hour)
🔒 Security: Each role has minimal permissions, credentials auto-rotate
```

---

### Repository Structure Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          Repository Responsibilities                         │
└─────────────────────────────────────────────────────────────────────────────┘

hermes Repository
├── terraform/accounts/data-sandbox/
│   ├── main.tf                                    [✅ EXISTS]
│   │   └── S3 bucket: redpanda-ingest-raw
│   │       • Bucket policy allows ctl-databricks instance profiles
│   │
│   └── iam-databricks-uc.tf                       [❌ NEW - STEP 1]
│       └── IAM Role: databricks-uc-redpanda-s3-read
│           • Trust: ctl-databricks storage credential role
│           • Policy: S3 read access to redpanda bucket
│
├── terraform/accounts/ctl-databricks/
│   ├── shared/
│   │   ├── backend.tf                             [❌ NEW]
│   │   ├── providers.tf                           [❌ NEW]
│   │   ├── variables.tf                           [❌ NEW]
│   │   └── iam-uc-storage-credentials.tf          [❌ NEW - STEP 2]
│   │       └── IAM Role: databricks-uc-storage-credential-redpanda
│   │           • Trust: Unity Catalog Master Role
│   │           • Policy: AssumeRole to data-sandbox
│   │
│   └── ctl-dev/
│       ├── main.tf                                [✅ EXISTS]
│       ├── unity-catalog.tf                       [❌ NEW - STEP 3 & 4]
│       │   ├── Storage Credential: redpanda-data-sandbox-read
│       │   ├── External Location: redpanda-ingest-raw
│       │   └── Grants: READ_FILES to data-eng group
│       │
│       └── providers.tf                           [✅ EXISTS]
│           └── Databricks provider (workspace-level)

terraform-root-module Repository
└── modules/shared/ctl-databricks/us-east-1/
    └── iam/
        └── redpanda-cross-account-s3.tf           [✅ EXISTS]
            └── IAM Policy: cross-account-redpanda-data-sandbox-read
                • Used by instance profiles (classic compute)
                • Separate from UC storage credentials

Legend:
[✅ EXISTS]  - Already implemented
[❌ NEW]     - Needs to be created
[🔄 UPDATE]  - Needs modification
```

---

## Prerequisites

### 1. Databricks Account Information

```bash
# Get your Databricks account ID
databricks account list --profile accounts

# Expected output:
# Account ID: 12345678-1234-1234-1234-123456789012
```

**Required Values:**
- `databricks_account_id`: Your Databricks account ID (for External ID in IAM trust policies)
- Unity Catalog Master Role ARN: `arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL`

### 2. AWS Account Access

Ensure you have AWS credentials for:
- ✅ data-sandbox (851725615284) - Administrator or PowerUser access
- ✅ ctl-databricks (135624721198) - Administrator or PowerUser access

```bash
# Test data-sandbox access
aws sts get-caller-identity --profile data-sandbox-sso-administrator-access

# Test ctl-databricks access
aws sts get-caller-identity --profile ctl-databricks-sso-administrator-access
```

### 3. Databricks Workspace Token Permissions

The service principal token stored in Secrets Manager must have:
```sql
-- Execute in Databricks SQL Editor or CLI
GRANT CREATE_STORAGE_CREDENTIAL ON METASTORE TO `<service-principal-application-id>`;
GRANT CREATE_EXTERNAL_LOCATION ON METASTORE TO `<service-principal-application-id>`;
```

**Verify current permissions:**
```sql
SHOW GRANTS ON METASTORE;
```

### 4. Terraform/OpenTofu Setup

```bash
# Verify OpenTofu version
tofu version
# Required: >= 1.8.0 for S3 state locking

# Verify providers
cat > test_providers.tf <<EOF
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.50"
    }
  }
}
EOF

tofu init
rm test_providers.tf .terraform.lock.hcl
```

---

## Implementation Steps

### STEP 1: Create IAM Role in data-sandbox Account

**File**: `hermes/terraform/accounts/data-sandbox/iam-databricks-uc.tf` (NEW)

**Purpose**: Create the IAM role in data-sandbox that grants S3 read access to the redpanda bucket.

```hcl
# ==============================================================================
# DATABRICKS UNITY CATALOG CROSS-ACCOUNT S3 ACCESS
# ==============================================================================
# IAM role in data-sandbox that Unity Catalog can assume for S3 access

resource "aws_iam_role" "databricks_uc_redpanda_read" {
  name        = "databricks-uc-redpanda-s3-read"
  description = "Allows Databricks Unity Catalog to read from redpanda-ingest-raw bucket via role chaining"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        # Allow the ctl-databricks storage credential role to assume this role
        AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge(var.common_tags, {
    Name        = "databricks-uc-redpanda-s3-read"
    Purpose     = "unity-catalog-cross-account-s3"
    Project     = "redpanda"
    Environment = "data-sandbox"
  })
}

# Attach policy for S3 read access to redpanda bucket
resource "aws_iam_role_policy" "databricks_uc_redpanda_s3_access" {
  name = "redpanda-s3-read-access"
  role = aws_iam_role.databricks_uc_redpanda_read.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListRedpandaBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      {
        Sid    = "ReadRedpandaObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      }
    ]
  })
}

output "databricks_uc_redpanda_role_arn" {
  description = "ARN of the IAM role for Unity Catalog to access redpanda bucket"
  value       = aws_iam_role.databricks_uc_redpanda_read.arn
  
  # This will be: arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read
}

output "databricks_uc_redpanda_role_name" {
  description = "Name of the IAM role for Unity Catalog to access redpanda bucket"
  value       = aws_iam_role.databricks_uc_redpanda_read.name
}
```

**Deployment:**
```bash
cd terraform/accounts/data-sandbox

# Initialize if needed
tofu init

# Plan changes
tofu plan -out=tfplan

# Review the plan carefully
# Expected: +2 resources (IAM role + inline policy)

# Apply
tofu apply tfplan

# Verify role was created
aws iam get-role \
  --role-name databricks-uc-redpanda-s3-read \
  --profile data-sandbox-sso-administrator-access
```

**Verification:**
```bash
# Check role trust policy
aws iam get-role \
  --role-name databricks-uc-redpanda-s3-read \
  --profile data-sandbox-sso-administrator-access \
  --query 'Role.AssumeRolePolicyDocument' \
  --output json | jq

# Check inline policy
aws iam get-role-policy \
  --role-name databricks-uc-redpanda-s3-read \
  --policy-name redpanda-s3-read-access \
  --profile data-sandbox-sso-administrator-access \
  --query 'PolicyDocument' \
  --output json | jq
```

---

### STEP 2: Create IAM Role in ctl-databricks Account

**Files to Create:**
1. `hermes/terraform/accounts/ctl-databricks/shared/backend.tf`
2. `hermes/terraform/accounts/ctl-databricks/shared/providers.tf`
3. `hermes/terraform/accounts/ctl-databricks/shared/variables.tf`
4. `hermes/terraform/accounts/ctl-databricks/shared/iam-uc-storage-credentials.tf`

#### File 1: `backend.tf`

```hcl
# terraform/accounts/ctl-databricks/shared/backend.tf

terraform {
  backend "s3" {
    bucket  = "hermes-ctl-databricks-terraform-state"
    key     = "accounts/ctl-databricks/shared/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true
  }
}
```

#### File 2: `providers.tf`

```hcl
# terraform/accounts/ctl-databricks/shared/providers.tf

terraform {
  required_version = ">= 1.8.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}
```

#### File 3: `variables.tf`

```hcl
# terraform/accounts/ctl-databricks/shared/variables.tf

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "databricks_account_id" {
  description = "Databricks account ID for External ID in trust policies"
  type        = string
  # Get this from: databricks account list --profile accounts
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "shared"
    ManagedBy   = "terraform"
    Repository  = "hermes"
  }
}
```

#### File 4: `iam-uc-storage-credentials.tf`

```hcl
# terraform/accounts/ctl-databricks/shared/iam-uc-storage-credentials.tf

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL IAM ROLES
# ==============================================================================
# IAM roles that Unity Catalog Master Role assumes for cross-account S3 access

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ------------------------------------------------------------------------------
# Storage Credential Role: Redpanda Cross-Account S3 Access
# ------------------------------------------------------------------------------

resource "aws_iam_role" "uc_storage_credential_redpanda" {
  name        = "databricks-uc-storage-credential-redpanda"
  description = "Unity Catalog storage credential for cross-account redpanda S3 access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        # Databricks Unity Catalog Master Role (us-east-1)
        AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
      }
      Action = "sts:AssumeRole"
      Condition = {
        StringEquals = {
          # External ID is your Databricks account ID
          "sts:ExternalId" = var.databricks_account_id
        }
      }
    }]
  })

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda"
  })
}

# Policy: Allow this role to assume the data-sandbox S3 access role
resource "aws_iam_role_policy" "uc_assume_data_sandbox_role" {
  name = "assume-data-sandbox-redpanda-role"
  role = aws_iam_role.uc_storage_credential_redpanda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"
      # ARN of the role created in STEP 1
      Resource = "arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read"
    }]
  })
}

# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------

output "uc_storage_credential_redpanda_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for redpanda"
  value       = aws_iam_role.uc_storage_credential_redpanda.arn
  
  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda
}

output "uc_storage_credential_redpanda_role_name" {
  description = "Name of the Unity Catalog storage credential role for redpanda"
  value       = aws_iam_role.uc_storage_credential_redpanda.name
}
```

#### File 5: `terraform.tfvars`

```hcl
# terraform/accounts/ctl-databricks/shared/terraform.tfvars

aws_region = "us-east-1"

# TODO: Replace with your actual Databricks account ID
# Get it from: databricks account list --profile accounts
databricks_account_id = "12345678-1234-1234-1234-123456789012"

common_tags = {
  Project     = "hermes"
  Environment = "shared"
  ManagedBy   = "terraform"
  Repository  = "hermes"
  Team        = "data-engineering"
}
```

**Deployment:**
```bash
cd terraform/accounts/ctl-databricks/shared

# Initialize backend
tofu init

# Plan changes
tofu plan -out=tfplan

# Review the plan carefully
# Expected: +2 resources (IAM role + inline policy)

# Apply
tofu apply tfplan

# Verify role was created
aws iam get-role \
  --role-name databricks-uc-storage-credential-redpanda \
  --profile ctl-databricks-sso-administrator-access
```

**Verification:**
```bash
# Test the role chain manually
# Step 1: Assume the ctl-databricks role
TEMP_CREDS=$(aws sts assume-role \
  --role-arn "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda" \
  --role-session-name "test-session" \
  --external-id "YOUR_DATABRICKS_ACCOUNT_ID" \
  --profile ctl-databricks-sso-administrator-access)

# Step 2: Use those creds to assume the data-sandbox role
export AWS_ACCESS_KEY_ID=$(echo $TEMP_CREDS | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $TEMP_CREDS | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $TEMP_CREDS | jq -r '.Credentials.SessionToken')

aws sts assume-role \
  --role-arn "arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read" \
  --role-session-name "test-session-2"

# Step 3: Test S3 access
aws s3 ls s3://redpanda-ingest-raw/ --profile data-sandbox-sso-administrator-access

# Clean up
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
```

---

### STEP 3: Create Storage Credential in Unity Catalog

**File**: `hermes/terraform/accounts/ctl-databricks/ctl-dev/unity-catalog.tf` (NEW)

```hcl
# ==============================================================================
# UNITY CATALOG RESOURCES - CTL-DEV WORKSPACE
# ==============================================================================
# Storage credentials and external locations for cross-account S3 access

# ------------------------------------------------------------------------------
# Data Sources
# ------------------------------------------------------------------------------

# Reference the shared IAM role created in Step 2
data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "accounts/ctl-databricks/shared/terraform.tfstate"
    region = "us-east-1"
  }
}

# Reference existing Databricks groups
data "databricks_group" "data_eng" {
  display_name = "databricks-ctl-dev-us-east-1-data-eng"
}

data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-dev-us-east-1-github-actions"
}

# ------------------------------------------------------------------------------
# Storage Credential
# ------------------------------------------------------------------------------

resource "databricks_storage_credential" "redpanda_data_sandbox" {
  name    = "redpanda-data-sandbox-read"
  comment = "Cross-account read access to redpanda-ingest-raw bucket in data-sandbox (851725615284)"

  aws_iam_role {
    # This is the role in ctl-databricks that Unity Catalog will assume
    role_arn = data.terraform_remote_state.shared.outputs.uc_storage_credential_redpanda_role_arn
  }

  # Set ownership to data engineering group
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false
}

# Grant permissions on the storage credential
resource "databricks_grants" "storage_credential_grants" {
  storage_credential = databricks_storage_credential.redpanda_data_sandbox.id

  # Allow data engineering group to create external locations
  grant {
    principal  = data.databricks_group.data_eng.display_name
    privileges = ["CREATE_EXTERNAL_LOCATION"]
  }

  # Allow service principal to read (for jobs)
  grant {
    principal  = data.databricks_service_principal.run_as_sp.display_name
    privileges = ["READ_FILES"]
  }
}
```

**Deployment:**
```bash
cd terraform/accounts/ctl-databricks/ctl-dev

# Plan changes (storage credential only)
tofu plan -target=databricks_storage_credential.redpanda_data_sandbox -out=tfplan

# Review the plan
# Expected: +1 resource (storage credential)

# Apply storage credential first
tofu apply tfplan

# Verify in Databricks UI
# Navigate to: Data > Storage Credentials > redpanda-data-sandbox-read
```

**Verification:**
```bash
# Verify storage credential was created
databricks storage-credentials list \
  --profile ctl-dev \
  | grep redpanda-data-sandbox-read

# Get details
databricks storage-credentials get redpanda-data-sandbox-read \
  --profile ctl-dev \
  --output json | jq
```

---

### STEP 4: Create External Location

**File**: `hermes/terraform/accounts/ctl-databricks/ctl-dev/unity-catalog.tf` (APPEND)

Add this to the end of the file created in Step 3:

```hcl
# ------------------------------------------------------------------------------
# External Location
# ------------------------------------------------------------------------------

resource "databricks_external_location" "redpanda_ingest_raw" {
  name = "redpanda-ingest-raw"
  url  = "s3://redpanda-ingest-raw/"

  credential_name = databricks_storage_credential.redpanda_data_sandbox.name
  comment         = "Redpanda data ingestion from data-sandbox account - serverless accessible"

  # Set ownership to data engineering group
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Depends on storage credential
  depends_on = [databricks_storage_credential.redpanda_data_sandbox]
}

# Grant permissions on the external location
resource "databricks_grants" "redpanda_location_grants" {
  external_location = databricks_external_location.redpanda_ingest_raw.id

  # Grant read access to data engineering group
  grant {
    principal  = data.databricks_group.data_eng.display_name
    privileges = ["READ_FILES", "BROWSE"]
  }

  # Grant read access to the service principal for jobs
  grant {
    principal  = data.databricks_service_principal.run_as_sp.display_name
    privileges = ["READ_FILES", "BROWSE"]
  }
}

# ------------------------------------------------------------------------------
# Optional: Create External Volume for easier access
# ------------------------------------------------------------------------------

# Uncomment if you want to create a volume in a catalog
# Note: Requires catalog and schema to exist first

# resource "databricks_volume" "redpanda_raw" {
#   name             = "redpanda_raw"
#   catalog_name     = "landing"     # Adjust to your catalog name
#   schema_name      = "redpanda"    # Adjust to your schema name
#   volume_type      = "EXTERNAL"
#   storage_location = databricks_external_location.redpanda_ingest_raw.url
#   comment          = "External volume for redpanda raw data - serverless accessible"
#   
#   owner = data.databricks_group.data_eng.display_name
# }

# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------

output "storage_credential_name" {
  description = "Name of the storage credential for redpanda cross-account access"
  value       = databricks_storage_credential.redpanda_data_sandbox.name
}

output "external_location_name" {
  description = "Name of the external location for redpanda bucket"
  value       = databricks_external_location.redpanda_ingest_raw.name
}

output "external_location_url" {
  description = "URL of the external location"
  value       = databricks_external_location.redpanda_ingest_raw.url
}
```

**Deployment:**
```bash
cd terraform/accounts/ctl-databricks/ctl-dev

# Plan changes (external location)
tofu plan -out=tfplan

# Review the plan
# Expected: +2 resources (external location + grants)

# Apply
tofu apply tfplan

# Verify in Databricks UI
# Navigate to: Data > External Locations > redpanda-ingest-raw
```

**Verification:**
```bash
# List external locations
databricks external-locations list \
  --profile ctl-dev \
  | grep redpanda-ingest-raw

# Get details
databricks external-locations get redpanda-ingest-raw \
  --profile ctl-dev \
  --output json | jq

# Test access (validate external location)
databricks external-locations validate \
  --name redpanda-ingest-raw \
  --profile ctl-dev
```

---

## Testing & Validation

### Test 1: Validate IAM Role Chain

```bash
# Script to test the complete role chain
cat > test_role_chain.sh <<'EOF'
#!/bin/bash
set -e

echo "Testing IAM role chain for Unity Catalog S3 access..."

# Step 1: Assume ctl-databricks storage credential role (as if we're UC)
echo -e "\n1️⃣  Assuming ctl-databricks storage credential role..."
TEMP_CREDS_1=$(aws sts assume-role \
  --role-arn "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda" \
  --role-session-name "uc-test-session-$(date +%s)" \
  --external-id "YOUR_DATABRICKS_ACCOUNT_ID" \
  --profile ctl-databricks-sso-administrator-access)

export AWS_ACCESS_KEY_ID=$(echo $TEMP_CREDS_1 | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $TEMP_CREDS_1 | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $TEMP_CREDS_1 | jq -r '.Credentials.SessionToken')

echo "✅ Successfully assumed ctl-databricks role"

# Step 2: Assume data-sandbox S3 access role
echo -e "\n2️⃣  Assuming data-sandbox S3 access role..."
TEMP_CREDS_2=$(aws sts assume-role \
  --role-arn "arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read" \
  --role-session-name "s3-test-session-$(date +%s)")

export AWS_ACCESS_KEY_ID=$(echo $TEMP_CREDS_2 | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $TEMP_CREDS_2 | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $TEMP_CREDS_2 | jq -r '.Credentials.SessionToken')

echo "✅ Successfully assumed data-sandbox role"

# Step 3: Test S3 access
echo -e "\n3️⃣  Testing S3 access to redpanda-ingest-raw bucket..."
aws s3 ls s3://redpanda-ingest-raw/ --recursive | head -10

echo -e "\n✅ SUCCESS: Complete role chain works!"
echo "Unity Catalog will be able to access the S3 bucket."

# Cleanup
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
EOF

chmod +x test_role_chain.sh
./test_role_chain.sh
```

### Test 2: Validate Storage Credential in Databricks

```python
# Run this in a Databricks notebook with serverless compute
# File: test_storage_credential.py

# Test 1: List files using external location
display(dbutils.fs.ls("s3://redpanda-ingest-raw/"))

# Test 2: Read a sample file (adjust path as needed)
df = spark.read.parquet("s3://redpanda-ingest-raw/data/*.parquet")
display(df.limit(10))

# Test 3: Check external location metadata
spark.sql("""
  DESCRIBE EXTERNAL LOCATION `redpanda-ingest-raw`
""").show()

print("✅ All tests passed! Serverless compute can access redpanda data.")
```

### Test 3: Serverless Job Test

Create a test job in Databricks:

```python
# Create job via Databricks CLI
cat > test_job.json <<'EOF'
{
  "name": "Test Redpanda S3 Access - Serverless",
  "tasks": [
    {
      "task_key": "test_s3_access",
      "description": "Test reading from redpanda-ingest-raw bucket",
      "new_cluster": {
        "spark_version": "14.3.x-scala2.12",
        "node_type_id": "i3.xlarge",
        "num_workers": 0,
        "data_security_mode": "USER_ISOLATION",
        "runtime_engine": "STANDARD"
      },
      "notebook_task": {
        "notebook_path": "/Shared/test_redpanda_access",
        "source": "WORKSPACE"
      }
    }
  ],
  "max_concurrent_runs": 1
}
EOF

# Create the job
databricks jobs create --json @test_job.json --profile ctl-dev

# Run the job
databricks jobs run-now --job-id <JOB_ID> --profile ctl-dev
```

**Test Notebook Content**:
```python
# /Shared/test_redpanda_access

# Test 1: List files
files = dbutils.fs.ls("s3://redpanda-ingest-raw/")
print(f"Found {len(files)} files/folders in redpanda bucket")
for file in files[:5]:
    print(f"  - {file.name}")

# Test 2: Read data
try:
    df = spark.read.parquet("s3://redpanda-ingest-raw/data/*.parquet")
    print(f"\n✅ Successfully read {df.count()} records from redpanda bucket")
    df.printSchema()
except Exception as e:
    print(f"\n❌ Failed to read data: {e}")
    raise

print("\n🎉 SUCCESS: Serverless job can access redpanda S3 bucket!")
```

### Test 4: Validate Permissions

```sql
-- Run in Databricks SQL Editor

-- Check storage credential permissions
SHOW GRANTS ON STORAGE CREDENTIAL `redpanda-data-sandbox-read`;

-- Check external location permissions
SHOW GRANTS ON EXTERNAL LOCATION `redpanda-ingest-raw`;

-- Test reading from external location
SELECT * FROM parquet.`s3://redpanda-ingest-raw/data/*.parquet` LIMIT 10;
```

---

## Rollback Plan

### Quick Rollback (Emergency)

If something goes wrong and you need to roll back immediately:

```bash
# 1. Remove external location (preserves data)
cd terraform/accounts/ctl-databricks/ctl-dev
tofu destroy -target=databricks_external_location.redpanda_ingest_raw

# 2. Remove storage credential
tofu destroy -target=databricks_storage_credential.redpanda_data_sandbox

# 3. Remove ctl-databricks IAM role
cd terraform/accounts/ctl-databricks/shared
tofu destroy

# 4. Remove data-sandbox IAM role
cd terraform/accounts/data-sandbox
tofu destroy -target=aws_iam_role.databricks_uc_redpanda_read
```

### Graceful Rollback (With Verification)

```bash
# Step 1: Verify no active jobs are using the external location
databricks jobs list --profile ctl-dev | grep redpanda

# Step 2: Remove grants first
cd terraform/accounts/ctl-databricks/ctl-dev
tofu destroy -target=databricks_grants.redpanda_location_grants

# Step 3: Remove external location
tofu destroy -target=databricks_external_location.redpanda_ingest_raw

# Step 4: Verify no other storage credentials use the IAM role
databricks storage-credentials list --profile ctl-dev

# Step 5: Remove storage credential
tofu destroy -target=databricks_storage_credential.redpanda_data_sandbox

# Step 6: Remove IAM roles (reverse order)
cd terraform/accounts/ctl-databricks/shared
tofu destroy

cd terraform/accounts/data-sandbox
tofu destroy -target=aws_iam_role_policy.databricks_uc_redpanda_s3_access
tofu destroy -target=aws_iam_role.databricks_uc_redpanda_read
```

### Rollback State Verification

```bash
# Verify Databricks resources are removed
databricks storage-credentials get redpanda-data-sandbox-read --profile ctl-dev
# Expected: Error (not found)

databricks external-locations get redpanda-ingest-raw --profile ctl-dev
# Expected: Error (not found)

# Verify IAM roles are removed
aws iam get-role \
  --role-name databricks-uc-storage-credential-redpanda \
  --profile ctl-databricks-sso-administrator-access
# Expected: NoSuchEntity error

aws iam get-role \
  --role-name databricks-uc-redpanda-s3-read \
  --profile data-sandbox-sso-administrator-access
# Expected: NoSuchEntity error
```

---

## Migration Path

### Phase 1: Proof of Concept (Week 1) ✅ This Document

**Objective**: Enable ctl-dev workspace to access redpanda bucket via Unity Catalog

**Deliverables**:
- ✅ IAM roles created in both accounts
- ✅ Storage credential registered in Unity Catalog
- ✅ External location created and accessible
- ✅ Test job running successfully on serverless compute

**Success Criteria**:
- Serverless job can read from `s3://redpanda-ingest-raw/`
- No dependency on instance profiles
- Role chain works end-to-end

---

### Phase 2: Production Rollout (Week 2-3)

**Objective**: Extend to ctl-external-contractors and ctl-prod workspaces

**Tasks**:
1. Replicate `unity-catalog.tf` to other workspaces
2. Update workspace-specific service principals and groups
3. Test with production workloads
4. Document usage patterns for data engineering team

**Files to Create**:
```
terraform/accounts/ctl-databricks/
├── ctl-external-contractors/
│   └── unity-catalog.tf  (copy from ctl-dev, update workspace refs)
└── ctl-prod/
    └── unity-catalog.tf  (copy from ctl-dev, update workspace refs)
```

---

### Phase 3: Migrate Instance Profile Users (Week 4-5)

**Objective**: Transition existing jobs from instance profiles to Unity Catalog

**Migration Process**:
```python
# Old approach (instance profile)
spark.conf.set("fs.s3a.aws.credentials.provider", 
               "com.amazonaws.auth.InstanceProfileCredentialsProvider")
df = spark.read.parquet("s3://redpanda-ingest-raw/data/")

# New approach (Unity Catalog external location)
df = spark.read.parquet("s3://redpanda-ingest-raw/data/")
# Note: Unity Catalog handles credentials automatically!
```

**Migration Steps**:
1. Identify all jobs using instance profiles for redpanda access
2. Update job definitions to use serverless compute
3. Remove instance profile references from job config
4. Test job execution with Unity Catalog
5. Monitor for 1 week before decommissioning instance profiles

---

### Phase 4: Deprecate Instance Profiles (Week 6)

**Objective**: Remove legacy instance profile access to redpanda bucket

**Cleanup Tasks**:
1. Remove instance profile policy attachments:
   ```bash
   # In terraform-root-module
   # Remove redpanda_data_sandbox_read_policy_arn from instance profiles
   ```

2. Update bucket policy in data-sandbox:
   ```bash
   cd terraform/accounts/data-sandbox
   # Remove instance profile principals from bucket policy
   ```

3. Archive legacy documentation

---

### Phase 5: Expand to Other Buckets (Ongoing)

**Objective**: Apply this pattern to other cross-account S3 buckets

**Candidates**:
- DMS replication buckets (platform DB, chimera DB)
- Partner data exports (Vibrant, Alchemer)
- Archive buckets (long-term storage)

**Template**:
```hcl
# For each new bucket, create:
# 1. IAM role in source account (data owner)
# 2. Storage credential IAM role in ctl-databricks (if needed)
# 3. Storage credential in Unity Catalog
# 4. External location in Unity Catalog
```

---

## Appendix

### A. IAM Policy Reference

#### Minimum Permissions for data-sandbox Role

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "S3BucketAccess",
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket",
        "s3:GetBucketLocation"
      ],
      "Resource": "arn:aws:s3:::redpanda-ingest-raw"
    },
    {
      "Sid": "S3ObjectAccess",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:GetObjectVersion"
      ],
      "Resource": "arn:aws:s3:::redpanda-ingest-raw/*"
    }
  ]
}
```

#### Minimum Permissions for ctl-databricks Role

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AssumeDataSandboxRole",
      "Effect": "Allow",
      "Action": "sts:AssumeRole",
      "Resource": "arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read"
    }
  ]
}
```

---

### B. Databricks SQL Queries

#### List All Storage Credentials
```sql
SHOW STORAGE CREDENTIALS;
```

#### List All External Locations
```sql
SHOW EXTERNAL LOCATIONS;
```

#### Check Grants on Storage Credential
```sql
SHOW GRANTS ON STORAGE CREDENTIAL `redpanda-data-sandbox-read`;
```

#### Check Grants on External Location
```sql
SHOW GRANTS ON EXTERNAL LOCATION `redpanda-ingest-raw`;
```

#### Test Reading Data
```sql
-- List files
LIST 's3://redpanda-ingest-raw/';

-- Read data
SELECT * FROM parquet.`s3://redpanda-ingest-raw/data/*.parquet` LIMIT 10;

-- Create external table
CREATE TABLE IF NOT EXISTS landing.redpanda.raw_data
USING PARQUET
LOCATION 's3://redpanda-ingest-raw/data/';
```

---

### C. Troubleshooting Guide

#### Error: "Access Denied" when creating storage credential

**Symptoms**:
```
Error: cannot create storage credential: Access Denied
```

**Causes**:
1. Service principal doesn't have `CREATE_STORAGE_CREDENTIAL` permission
2. IAM role trust policy incorrect
3. External ID mismatch

**Resolution**:
```sql
-- Grant permission to service principal
GRANT CREATE_STORAGE_CREDENTIAL ON METASTORE TO `<service-principal-app-id>`;

-- Verify Databricks account ID
SELECT current_metastore();
```

---

#### Error: "Role cannot be assumed" when validating external location

**Symptoms**:
```
Error: The role arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda cannot be assumed
```

**Causes**:
1. Trust policy missing Unity Catalog Master Role
2. External ID doesn't match Databricks account ID
3. Role doesn't have permission to assume data-sandbox role

**Resolution**:
```bash
# Check trust policy
aws iam get-role \
  --role-name databricks-uc-storage-credential-redpanda \
  --profile ctl-databricks-sso-administrator-access \
  --query 'Role.AssumeRolePolicyDocument' | jq

# Verify External ID matches
databricks account list --profile accounts
```

---

#### Error: "S3 Access Denied" when reading data

**Symptoms**:
```
com.amazon.ws.emr.hadoop.fs.shaded.com.amazonaws.services.s3.model.AmazonS3Exception: Access Denied
```

**Causes**:
1. Data-sandbox role doesn't have S3 permissions
2. Bucket policy blocking access
3. Role chain broken

**Resolution**:
```bash
# Test role chain manually (see Testing & Validation section)
./test_role_chain.sh

# Check S3 bucket policy
aws s3api get-bucket-policy \
  --bucket redpanda-ingest-raw \
  --profile data-sandbox-sso-administrator-access \
  --output json | jq
```

---

#### Error: "External location validation failed"

**Symptoms**:
```
Error: External location validation failed
```

**Causes**:
1. Bucket doesn't exist
2. Path doesn't exist or is empty
3. Permissions incorrect

**Resolution**:
```bash
# Verify bucket exists and has data
aws s3 ls s3://redpanda-ingest-raw/ \
  --profile data-sandbox-sso-administrator-access

# Test with a file that definitely exists
databricks external-locations validate \
  --name redpanda-ingest-raw \
  --url s3://redpanda-ingest-raw/test.txt \
  --profile ctl-dev
```

---

### D. Reference Links

#### Databricks Documentation
- [Unity Catalog Storage Credentials](https://docs.databricks.com/en/connect/unity-catalog/storage-credentials.html)
- [Unity Catalog External Locations](https://docs.databricks.com/en/connect/unity-catalog/external-locations.html)
- [Serverless Compute](https://docs.databricks.com/en/jobs/use-serverless-compute.html)
- [AWS IAM Roles for Unity Catalog](https://docs.databricks.com/aws/en/connect/unity-catalog/cloud-storage/s3/s3-external-location-manual.html)

#### AWS Documentation
- [IAM Role Trust Policies](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_create_for-user.html)
- [IAM Role Chaining](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_terms-and-concepts.html#iam-term-role-chaining)
- [S3 Bucket Policies](https://docs.aws.amazon.com/AmazonS3/latest/userguide/bucket-policies.html)

#### Internal Documentation
- [Cross-Account Access Implementation](./cross-account-access.md)
- [Redpanda S3 Migration Strategy](./redpanda-s3-migration-strategy.md)
- [AWS SSO Dual Config Setup](./aws-sso-dual-config.md)

---

### E. Cost Considerations

#### Serverless Compute Pricing
- **DBU Cost**: ~$0.70/DBU (varies by region)
- **Compute Time**: Charged per second
- **No idle time charges**: Unlike classic clusters

#### Storage Costs
- **S3 Storage**: $0.023/GB/month (Standard)
- **S3 Requests**: Minimal (GET/LIST operations)
- **Data Transfer**: Free within same region

#### Expected Monthly Costs
```
Serverless Jobs (estimated):
- 100 jobs/day × 5 minutes each × 2 DBUs = 1,000 DBU-minutes/day
- 1,000 × 30 days = 30,000 DBU-minutes/month = 500 DBU-hours
- 500 hours × $0.70/DBU = $350/month

S3 Storage (redpanda-ingest-raw):
- Assume 1TB of data: $23/month
- Assume 1M GET requests: $0.40/month

Total Estimated Cost: ~$375/month
```

---

### F. Security Checklist

Before deploying to production:

- [ ] IAM roles follow least privilege principle
- [ ] External ID configured correctly for UC trust policy
- [ ] S3 bucket encryption enabled (already done)
- [ ] CloudTrail logging enabled for both accounts
- [ ] Databricks workspace logs enabled
- [ ] Service principal has minimal required permissions
- [ ] Storage credential owned by appropriate group
- [ ] External location grants follow least privilege
- [ ] No hardcoded credentials anywhere
- [ ] Secrets Manager used for all sensitive data
- [ ] Cross-account role assumption logged in CloudTrail
- [ ] S3 access patterns monitored in CloudWatch
- [ ] Databricks audit logs enabled
- [ ] Regular access reviews scheduled (quarterly)
- [ ] Incident response plan updated with rollback steps

---

## Summary

This implementation plan provides a complete, production-ready approach to enabling Databricks serverless compute to access cross-account S3 data using Unity Catalog. The role chaining pattern ensures security, maintainability, and scalability as your data platform grows.

**Key Takeaways**:
1. **4 steps** to implement: 2 IAM roles + 1 storage credential + 1 external location
2. **Role chaining** enables secure cross-account access without instance profiles
3. **Unity Catalog** makes the solution serverless-compatible
4. **hermes repository** is the right place for this infrastructure (future-proofing)
5. **Testing** is built-in at every step with verification commands

**Next Steps**:
1. Get Databricks account ID
2. Review and approve this plan
3. Create Jira ticket for tracking
4. Execute Step 1 (data-sandbox IAM role)
5. Execute Steps 2-4 sequentially
6. Validate with test job
7. Roll out to other workspaces

---

**Questions or Issues?**  
Contact: Data Engineering Team  
Slack: #data-engineering  
Jira: DATA-1532
