# Databricks Service Credentials for AWS Secrets Manager Access

## Overview

This document describes the architecture and implementation pattern for accessing AWS Secrets Manager from Databricks Serverless Compute using Unity Catalog Service Credentials.

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Why Service Credentials?](#why-service-credentials)
- [Components](#components)
- [Data Flow](#data-flow)
- [Implementation Guide](#implementation-guide)
- [Usage Examples](#usage-examples)
- [Comparison: Storage vs Service Credentials](#comparison-storage-vs-service-credentials)
- [Troubleshooting](#troubleshooting)
- [References](#references)

## Architecture Overview

Unity Catalog Service Credentials provide a Unity Catalog-governed way to access non-storage AWS services (like Secrets Manager, Glue, Bedrock, Kinesis) from Databricks compute, including serverless.

```
┌─────────────────────────────────────────────────────────────────┐
│                    Databricks Workspace                          │
│  ┌────────────────────────────────────────────────────────┐     │
│  │  Developer Notebook (Serverless Compute)               │     │
│  │                                                         │     │
│  │  import boto3                                          │     │
│  │  session = boto3.Session(                             │     │
│  │      botocore_session=dbutils.credentials             │     │
│  │          .getServiceCredentialsProvider('secrets-access'))│  │
│  │  sm = session.client('secretsmanager')                │     │
│  │  secret = sm.get_secret_value(...)                    │     │
│  └─────────────────┬──────────────────────────────────────┘     │
│                    │                                             │
│                    │ 1. Request credentials for 'secrets-access' │
│                    ▼                                             │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │        Unity Catalog (Credential Vending)               │    │
│  │  - Checks ACCESS privilege on service credential        │    │
│  │  - Performs STS:AssumeRole (NO S3 downscoping)          │    │
│  │  - Returns full temporary AWS credentials               │    │
│  └─────────────────┬───────────────────────────────────────┘    │
└────────────────────┼─────────────────────────────────────────────┘
                     │
                     │ 2. STS:AssumeRole
                     │    ExternalId = <databricks-account-id>
                     ▼
   ┌───────────────────────────────────────────────────────────┐
   │  AWS Account: ctl-databricks (135624721198)               │
   │  ┌─────────────────────────────────────────────────┐      │
   │  │  IAM Role:                                       │      │
   │  │  databricks-service-credential-secrets          │      │
   │  │                                                  │      │
   │  │  Trust Policy:                                   │      │
   │  │  - Unity Catalog Master Role (414351767826)     │      │
   │  │    with ExternalId condition                    │      │
   │  │  - Self-assuming (required by Unity Catalog)    │      │
   │  │                                                  │      │
   │  │  Permissions:                                    │      │
   │  │  - secretsmanager:GetSecretValue                │      │
   │  │  - secretsmanager:GetResourcePolicy             │      │
   │  │    on arn:aws:secretsmanager:*:*:secret:databricks/*│ │
   │  └────────────────┬────────────────────────────────┘      │
   │                   │                                        │
   │                   │ 3. Access secrets with prefix          │
   │                   │    "databricks/"                       │
   │                   ▼                                        │
   │  ┌───────────────────────────────────────────────┐        │
   │  │  AWS Secrets Manager                          │        │
   │  │  - databricks/my-secret                       │        │
   │  │  - databricks/api-keys                        │        │
   │  │  - databricks/credentials                     │        │
   │  └───────────────────────────────────────────────┘        │
   └───────────────────────────────────────────────────────────┘
```

## Why Service Credentials?

### The Problem with Storage Credentials

Unity Catalog Storage Credentials implement **credential vending with S3-path downscoping**:

1. When serverless compute accesses a Storage Credential, Databricks calls `STS:AssumeRole`
2. Databricks issues a **scoped-down temporary credential** restricted to:
   - Only S3 API operations (`s3:GetObject`, `s3:PutObject`, etc.)
   - Only specific S3 paths defined in the External Location

**The vended token never includes non-S3 permissions**, regardless of what's in the IAM role policy. This scoping happens at the Databricks platform layer, not at the IAM policy layer.

### The Solution: Service Credentials

Service Credentials (GA since DBR 16.2+) are purpose-built for accessing **non-storage AWS services**:

- `purpose = "SERVICE"` (not `"STORAGE"`)
- **No S3-path downscoping** — credentials include all permissions from the IAM role
- Access governed by `ACCESS` privilege (not `READ_FILES`/`WRITE_FILES`)
- No External Location concept — direct access to AWS services
- Uses the same trust pattern: UC Master Role → IAM Role with ExternalId

## Components

### 1. IAM Role (Shared Infrastructure)

**Location**: `terraform/accounts/ctl-databricks/shared-infrastructure/main.tf`

```hcl
module "uc_service_credential_secrets" {
  source = "../../../modules/iam/role"

  name = "databricks-service-credential-secrets"

  # Trust policy
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Unity Catalog Master Role can assume
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.databricks_account_id
          }
        }
      },
      {
        # Self-assuming (required by Unity Catalog)
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-service-credential-secrets"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  # Permissions
  inline_policies = {
    secrets-manager-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "GetSecrets"
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue",
            "secretsmanager:GetResourcePolicy"
          ]
          Resource = "arn:aws:secretsmanager:us-east-1:135624721198:secret:databricks/*"
        }
      ]
    })
  }
}
```

**Key Points**:
- Shared across all workspaces
- Applied once in shared-infrastructure
- Trust relationship includes both UC Master Role AND self-assuming capability
- **Requires two-run deployment** to avoid circular dependency (see Deployment section below)

### 2. Service Credential (Per Workspace)

**Location**: `terraform/accounts/ctl-databricks/{workspace}/unity_catalog.tf`

```hcl
module "secrets_service_credential" {
  source = "../../../modules/databricks/service-credential"

  name    = "secrets-access"
  comment = "Service credential for accessing AWS Secrets Manager"

  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_secrets_role_arn

  owner         = data.databricks_group.data_eng.display_name
  force_destroy = false

  grants = {
    (data.databricks_group.data_eng.display_name)                = ["ACCESS"]
    (data.databricks_service_principal.run_as_sp.application_id) = ["ACCESS"]
  }
}
```

**Key Points**:
- Created in each workspace (ctl-dev, ctl-external-contractors, etc.)
- References the shared IAM role
- Grants `ACCESS` privilege to authorized principals

### 3. Reusable Module

**Location**: `terraform/modules/databricks/service-credential/`

The module encapsulates the pattern for creating service credentials:

```hcl
resource "databricks_credential" "this" {
  name          = var.name
  purpose       = "SERVICE"  # <- Critical difference from storage credentials
  comment       = var.comment
  owner         = var.owner
  force_destroy = var.force_destroy

  aws_iam_role {
    role_arn = var.role_arn
  }
}

resource "databricks_grants" "this" {
  credential = databricks_credential.this.id

  dynamic "grant" {
    for_each = var.grants
    content {
      principal  = grant.key
      privileges = grant.value  # Only "ACCESS" is valid
    }
  }
}
```

## Data Flow

```
┌────────────────────────────────────────────────────────────────┐
│ Step 1: Developer Request                                      │
├────────────────────────────────────────────────────────────────┤
│ Notebook executes:                                             │
│   session = boto3.Session(                                     │
│     botocore_session=dbutils.credentials                       │
│         .getServiceCredentialsProvider('secrets-access')       │
│   )                                                             │
└─────────────────────────┬──────────────────────────────────────┘
                          │
                          ▼
┌────────────────────────────────────────────────────────────────┐
│ Step 2: Unity Catalog Authorization Check                      │
├────────────────────────────────────────────────────────────────┤
│ Unity Catalog verifies:                                        │
│  ✓ Service credential 'secrets-access' exists                 │
│  ✓ Requesting user/SP has ACCESS privilege                   │
│  ✓ Credential is purpose = "SERVICE"                          │
└─────────────────────────┬──────────────────────────────────────┘
                          │
                          ▼
┌────────────────────────────────────────────────────────────────┐
│ Step 3: Credential Vending (No Downscoping)                    │
├────────────────────────────────────────────────────────────────┤
│ Unity Catalog:                                                 │
│  1. Calls AWS STS:AssumeRole on IAM role                      │
│     with ExternalId = databricks_account_id                   │
│  2. Receives temporary AWS credentials                        │
│  3. Returns credentials to notebook WITHOUT downscoping       │
│     (includes ALL permissions from IAM role)                  │
└─────────────────────────┬──────────────────────────────────────┘
                          │
                          ▼
┌────────────────────────────────────────────────────────────────┐
│ Step 4: AWS Service Access                                     │
├────────────────────────────────────────────────────────────────┤
│ Notebook code:                                                 │
│  sm = session.client('secretsmanager')                        │
│  secret = sm.get_secret_value(                                │
│      SecretId='databricks/my-secret'                          │
│  )                                                              │
│                                                                │
│ AWS evaluates request against IAM role permissions:           │
│  ✓ Action: secretsmanager:GetSecretValue                     │
│  ✓ Resource: databricks/* pattern match                      │
│  → ALLOW                                                       │
└────────────────────────────────────────────────────────────────┘
```

## Implementation Guide

### Prerequisites

1. Databricks workspace on DBR 16.2+ (for Service Credentials GA support)
2. Unity Catalog enabled
3. AWS account with Secrets Manager
4. Databricks account ID for ExternalId in trust policy

### Step 1: Apply Shared Infrastructure

```bash
cd terraform/accounts/ctl-databricks/shared-infrastructure
terraform init
terraform plan
terraform apply
```

This creates the IAM role `databricks-service-credential-secrets` with:
- Trust relationship to Unity Catalog Master Role
- Permissions to read secrets with `databricks/*` prefix

**Important: Two-Run Deployment Required**

The IAM role requires **two separate Terraform applies** due to a circular dependency with self-assuming trust:

**First Apply** (creates role without self-reference):
```bash
cd terraform/accounts/ctl-databricks/shared-infrastructure

# Set first_run = true in terraform.tfvars
terraform apply
```

**Second Apply** (adds self-assuming trust required by Unity Catalog):
```bash
# Set first_run = false in terraform.tfvars
terraform apply
```

This two-run pattern is required because:
1. The role can't reference itself in its trust policy before it exists (AWS limitation)
2. Unity Catalog requires self-assuming permission since Jan 2025 for credential validation
3. After the first apply, the role exists and can safely be referenced in its own trust policy

See [Databricks Unity Catalog AWS setup](https://docs.databricks.com/data-governance/unity-catalog/get-started.html#cloud-tenant-setup-aws) for more details.

### Step 2: Apply Workspace Configuration

For each workspace (ctl-dev, ctl-external-contractors, etc.):

```bash
cd terraform/accounts/ctl-databricks/ctl-dev
terraform init
terraform plan
terraform apply
```

This creates the service credential in each workspace and grants ACCESS to authorized principals.

### Step 3: Verification

**Check service credential exists:**

```sql
-- Run in Databricks SQL or notebook
DESCRIBE SERVICE CREDENTIAL `secrets-access`;
```

**Check grants:**

```sql
SHOW GRANTS ON SERVICE CREDENTIAL `secrets-access`;
```

**Test access from notebook:**

```python
import boto3

# Get credentials via service credential
session = boto3.Session(
    botocore_session=dbutils.credentials.getServiceCredentialsProvider('secrets-access'),
    region_name='us-east-1'
)

# Test Secrets Manager access
sm = session.client('secretsmanager')
response = sm.get_secret_value(SecretId='databricks/test-secret')
print("✓ Successfully accessed secret!")
print(f"Secret value: {response['SecretString']}")
```

## Usage Examples

### Basic Usage in Notebook

```python
import boto3
import json

# Initialize boto3 session with service credential
session = boto3.Session(
    botocore_session=dbutils.credentials.getServiceCredentialsProvider('secrets-access'),
    region_name='us-east-1'
)

# Create Secrets Manager client
sm = session.client('secretsmanager')

# Get a secret
secret_response = sm.get_secret_value(SecretId='databricks/api-key')
secret_data = json.loads(secret_response['SecretString'])

# Use the secret
api_key = secret_data['key']
print(f"Retrieved API key: {api_key[:4]}...")
```

### Using in Scalar Python UDFs (Serverless)

For scalar Python UDFs on serverless, use `databricks.service_credentials` instead of `dbutils`:

```python
from databricks.service_credentials import getServiceCredentialsProvider
import boto3

def get_secret_udf(secret_name):
    """UDF to retrieve secrets from AWS Secrets Manager"""
    session = boto3.Session(
        botocore_session=getServiceCredentialsProvider('secrets-access'),
        region_name='us-east-1'
    )
    sm = session.client('secretsmanager')
    response = sm.get_secret_value(SecretId=f'databricks/{secret_name}')
    return response['SecretString']

# Register UDF
spark.udf.register("get_secret", get_secret_udf)

# Use in SQL
spark.sql("SELECT get_secret('api-key') as api_key").show()
```

### Caching Secrets for Performance

```python
import boto3
import json
from functools import lru_cache

@lru_cache(maxsize=128)
def get_cached_secret(secret_name: str) -> dict:
    """Cached secret retrieval to minimize API calls"""
    session = boto3.Session(
        botocore_session=dbutils.credentials.getServiceCredentialsProvider('secrets-access'),
        region_name='us-east-1'
    )
    sm = session.client('secretsmanager')
    response = sm.get_secret_value(SecretId=secret_name)
    return json.loads(response['SecretString'])

# Use cached version
db_credentials = get_cached_secret('databricks/database-credentials')
```

### Error Handling

```python
import boto3
from botocore.exceptions import ClientError

def get_secret_safe(secret_name: str):
    """Safe secret retrieval with error handling"""
    try:
        session = boto3.Session(
            botocore_session=dbutils.credentials.getServiceCredentialsProvider('secrets-access'),
            region_name='us-east-1'
        )
        sm = session.client('secretsmanager')
        response = sm.get_secret_value(SecretId=secret_name)
        return response['SecretString']
    
    except ClientError as e:
        error_code = e.response['Error']['Code']
        
        if error_code == 'ResourceNotFoundException':
            print(f"Secret {secret_name} not found")
        elif error_code == 'AccessDeniedException':
            print(f"Access denied to secret {secret_name}")
        elif error_code == 'InvalidRequestException':
            print(f"Invalid request for secret {secret_name}")
        else:
            print(f"Unexpected error: {error_code}")
        
        raise
```

## Comparison: Storage vs Service Credentials

| Feature | Storage Credential | Service Credential |
|---------|-------------------|-------------------|
| **Purpose** | Access to S3 and compatible storage | Access to non-storage AWS services |
| **Databricks Resource** | `databricks_storage_credential` | `databricks_credential` with `purpose = "SERVICE"` |
| **Credential Vending** | **Downscoped to S3 paths** | **Full IAM role permissions** |
| **Valid Privileges** | `READ_FILES`, `WRITE_FILES`, `CREATE_EXTERNAL_LOCATION`, `ALL_PRIVILEGES` | `ACCESS` |
| **Associated Resource** | External Location (defines S3 paths) | None (direct service access) |
| **Serverless Support** | Yes | Yes (DBR 16.2+) |
| **Use Cases** | - Reading data lakes<br>- Writing to data warehouses<br>- Unity Catalog external tables | - Secrets Manager<br>- AWS Glue<br>- Bedrock<br>- Kinesis<br>- Any AWS service |
| **Developer API** | Transparent (via external locations) | `dbutils.credentials.getServiceCredentialsProvider()` |
| **Example Use** | `spark.read.format("delta").load("s3://bucket/path")` | `boto3.Session(botocore_session=...)` |

### Key Architectural Difference

```
Storage Credential (with downscoping):
  Unity Catalog → AssumeRole → Downscope to S3 only → Application
                                     ↓
                        Even if IAM role has secretsmanager:*,
                        the vended token will NOT include it

Service Credential (no downscoping):
  Unity Catalog → AssumeRole → Return full credentials → Application
                                     ↓
                        Vended token includes ALL IAM role permissions
```

## Troubleshooting

### Error: "Service credential not found"

**Symptom:**
```
ResourceDoesNotExist: Service credential 'secrets-access' does not exist
```

**Solution:**
- Verify the credential was created: `DESCRIBE SERVICE CREDENTIAL \`secrets-access\``
- Check you're in the correct workspace
- Ensure Terraform apply completed successfully

### Error: "Access denied"

**Symptom:**
```
PermissionDenied: User does not have ACCESS privilege on service credential
```

**Solution:**
- Check grants: `SHOW GRANTS ON SERVICE CREDENTIAL \`secrets-access\``
- Verify you're a member of an authorized group (e.g., data-eng)
- For service principals, verify the application_id is in the grants

### Error: "Could not assume role"

**Symptom:**
```
ClientError: An error occurred (AccessDenied) when calling the AssumeRole operation
```

**Solution:**
1. Verify ExternalId in IAM trust policy matches Databricks account ID
2. Verify UC Master Role ARN is correct in trust policy
3. Ensure role has self-assuming permission
4. Check role permissions are not denied by SCPs

### Error: "Secret not found in Secrets Manager"

**Symptom:**
```
ResourceNotFoundException: Secrets Manager can't find the specified secret
```

**Solution:**
- Verify secret exists: `aws secretsmanager list-secrets --profile ctl-databricks`
- Check secret name format (must start with `databricks/` based on IAM policy)
- Verify region matches (us-east-1)

### Serverless Environment Version

For scalar Python UDFs, ensure serverless environment version 3+:

```python
# Use this for UDFs on serverless
from databricks.service_credentials import getServiceCredentialsProvider

# NOT this (only works in dbutils context)
# dbutils.credentials.getServiceCredentialsProvider()
```

## Best Practices

1. **Use descriptive credential names**: Use names like `secrets-access`, `glue-access` that clearly indicate the service
2. **Scope IAM permissions**: Use resource ARN patterns (e.g., `databricks/*`) to limit access
3. **Use groups for access control**: Grant ACCESS to groups, not individual users
4. **Document secret naming conventions**: Use consistent prefixes (e.g., `databricks/`) for discoverability
5. **Cache secrets**: Use caching to minimize API calls and improve performance
6. **Rotate secrets regularly**: Implement secret rotation policies in AWS Secrets Manager
7. **Monitor usage**: Enable CloudTrail logging for Secrets Manager API calls
8. **Test in dev first**: Always test service credentials in dev workspace before promoting to production

## Future Use Cases

This pattern can be extended to other AWS services:

### AWS Glue

```hcl
module "uc_service_credential_glue" {
  source = "../../../modules/iam/role"
  name   = "databricks-service-credential-glue"
  
  inline_policies = {
    glue-catalog-read = jsonencode({
      Statement = [{
        Effect   = "Allow"
        Action   = ["glue:GetDatabase", "glue:GetTable", "glue:GetPartitions"]
        Resource = "*"
      }]
    })
  }
}
```

### AWS Bedrock

```hcl
module "uc_service_credential_bedrock" {
  source = "../../../modules/iam/role"
  name   = "databricks-service-credential-bedrock"
  
  inline_policies = {
    bedrock-invoke = jsonencode({
      Statement = [{
        Effect   = "Allow"
        Action   = ["bedrock:InvokeModel"]
        Resource = "arn:aws:bedrock:*:*:model/*"
      }]
    })
  }
}
```

### AWS Kinesis

```hcl
module "uc_service_credential_kinesis" {
  source = "../../../modules/iam/role"
  name   = "databricks-service-credential-kinesis"
  
  inline_policies = {
    kinesis-read = jsonencode({
      Statement = [{
        Effect   = "Allow"
        Action   = ["kinesis:GetRecords", "kinesis:GetShardIterator", "kinesis:DescribeStream"]
        Resource = "arn:aws:kinesis:*:*:stream/databricks-*"
      }]
    })
  }
}
```

## References

- [Databricks: Create Service Credentials (AWS)](https://docs.databricks.com/aws/en/connect/unity-catalog/cloud-services/service-credentials)
- [Databricks: Use Service Credentials](https://docs.databricks.com/aws/en/connect/unity-catalog/cloud-services/use-service-credentials)
- [Databricks: Credential Vending](https://docs.databricks.com/aws/en/external-access/credential-vending)
- [Terraform: databricks_credential resource](https://registry.terraform.io/providers/databricks/databricks/latest/docs/resources/credential)
- [AWS: Secrets Manager Best Practices](https://docs.aws.amazon.com/secretsmanager/latest/userguide/best-practices.html)
- [Original Gist](https://gist.github.com/ankit481/be2d0d7bdc1106b6b828874e3a3549d4)

## Summary

Unity Catalog Service Credentials provide a governed, auditable way to access AWS services like Secrets Manager from Databricks serverless compute. The key insight is understanding that **Service Credentials do not perform S3-path downscoping**, unlike Storage Credentials, making them suitable for non-storage AWS services.

The implementation follows a shared infrastructure pattern:
1. One IAM role (shared across workspaces)
2. One service credential per workspace (referencing the shared role)
3. Unity Catalog governs access via ACCESS privilege

This pattern can be extended to any AWS service that requires IAM authentication, providing a consistent, reusable approach to cross-service integration.
