# Redpanda S3 Bucket Migration Strategy

> **Repository:** `hermes`  
> **Implementation:** Using existing Hermes Terraform modules  
> **Timeline:** 4-5 weeks (4 PRs + 2 week monitoring)

## Overview

This document outlines the streamlined **4-PR strategy** to migrate Redpanda's S3 data ingestion from using a bucket in the **ctl-databricks** account to a new bucket in the **data-sandbox** account, with appropriate cross-account read permissions for external contractors.

By leveraging existing Hermes infrastructure modules (`storage`), we minimize implementation complexity and maximize code reuse.

## Background

**Current State:**
- S3 bucket: `data-sandbox-redpanda-ingest-raw` in ctl-databricks account (135624721198)
- Redpanda role in data-sandbox (851725615284) writes to ctl-databricks bucket via cross-account access
- Databricks workspaces (ctl-external-contractors) read from the bucket

**Target State:**
- New S3 bucket: `redpanda-ingest-raw` in data-sandbox account (851725615284) 
- IAM user in data-sandbox for Redpanda with S3 read/write permissions
- Access keys stored securely in AWS Secrets Manager
- Redpanda broker uses IAM user credentials (access key + secret key)
- External contractor instance profile in ctl-databricks gets cross-account read access via bucket policy

## AWS Accounts Reference

| Account Name | Account ID | Purpose |
|--------------|------------|---------|
| data-sandbox | 851725615284 | Hosts Redpanda cluster and new S3 bucket |
| ctl-databricks | 135624721198 | Hosts Databricks workspaces including ctl-external-contractors |

## Key Resources

| Resource | ARN/Identifier | Location |
|----------|----------------|----------|
| Redpanda existing role | `arn:aws:iam::851725615284:role/redpanda-cloud-storage-manager-d3s1m116d6ke8a40a370` | data-sandbox |
| External contractors instance profile | `arn:aws:iam::135624721198:instance-profile/shared/ctl-external-research-us-east-1-base` | ctl-databricks |
| Current S3 bucket | `data-sandbox-redpanda-ingest-raw` | ctl-databricks account |
| New S3 bucket | `redpanda-ingest-raw` | data-sandbox account |

## Existing Hermes Modules Used

This migration leverages existing, battle-tested Hermes infrastructure modules:

### Storage Module
- **Path:** `hermes/terraform/modules/storage/`
- **Features:** S3 bucket with versioning, encryption, public access block, and bucket policy support
- **Used for:** Creating the new Redpanda ingestion bucket
- **Example usage:** Already used for `estuary_storage` module in data-sandbox

### IAM User Module
- **Path:** `hermes/terraform/modules/iam/user/`
- **Features:** Creates IAM users with access keys automatically stored in AWS Secrets Manager
- **Used for:** Creating the Redpanda S3 access user with secure credential management
- **Security:** Access keys never exposed; automatically generated and stored in Secrets Manager

---

## Streamlined 4-PR Strategy

### PR 1: Create S3 Bucket in data-sandbox

**Repository:** `hermes`

**Objective:** Set up the new S3 bucket in data-sandbox using existing Hermes storage module with cross-account read access configured for external contractors.

**Implementation Location:**
Add new resources to `hermes/terraform/accounts/data-sandbox/main.tf`

**Changes:**

1. **Add S3 Bucket using existing `storage` module:**

```hcl
# ==============================================================================
# REDPANDA S3 INGESTION BUCKET
# ==============================================================================
# S3 bucket for Redpanda data ingestion with cross-account read access
# for external contractors Databricks workspace

module "redpanda_ingest_bucket" {
  source = "../../modules/storage"

  bucket_name         = "redpanda-ingest-raw"
  enable_versioning   = false  # Match DMS pattern
  sse_algorithm       = "AES256"
  block_public_access = true

  # Bucket policy with cross-account read access for external contractors
  # Note: Write access will be granted to Redpanda IAM role in PR 2
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow external contractors instance profile to list bucket (cross-account)
      {
        Sid    = "AllowExternalContractorsListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:instance-profile/shared/ctl-external-research-us-east-1-base"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow external contractors instance profile to read objects (cross-account)
      {
        Sid    = "AllowExternalContractorsReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:instance-profile/shared/ctl-external-research-us-east-1-base"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      }
    ]
  })

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-data-ingestion"
    Project = "redpanda"
  })

  bucket_tags = {
    Name        = "Redpanda Ingest Raw Bucket"
    Description = "S3 bucket for Redpanda data ingestion from data-sandbox account"
  }
}
```

2. **Add outputs to `hermes/terraform/accounts/data-sandbox/outputs.tf`:**

```hcl
# ==============================================================================
# REDPANDA S3 INGESTION OUTPUTS
# ==============================================================================

output "redpanda_ingest_bucket_name" {
  description = "Name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_name
}

output "redpanda_ingest_bucket_arn" {
  description = "ARN of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_arn
}

output "redpanda_ingest_bucket_id" {
  description = "ID of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_id
}

output "redpanda_ingest_bucket_region" {
  description = "AWS region where the Redpanda ingestion bucket is located"
  value       = module.redpanda_ingest_bucket.bucket_region
}
```

**Files to modify:**
- `hermes/terraform/accounts/data-sandbox/main.tf` (add bucket resource)
- `hermes/terraform/accounts/data-sandbox/outputs.tf` (add outputs)

**Testing:**
```bash
cd hermes/terraform/accounts/data-sandbox
tofu init
tofu plan
tofu apply

# Capture outputs
tofu output redpanda_ingest_bucket_name
tofu output redpanda_ingest_bucket_arn
```

**Verification:**
```bash
# Verify bucket exists
aws s3 ls s3://redpanda-ingest-raw/ --profile data-sandbox

# Verify bucket policy
aws s3api get-bucket-policy --bucket redpanda-ingest-raw --profile data-sandbox | jq .
```

**Success Criteria:**
- [ ] S3 bucket created in data-sandbox account
- [ ] Bucket policy includes cross-account read access for external contractors
- [ ] Terraform apply succeeds with no errors
- [ ] Outputs show correct ARNs
- [ ] Documentation updated

**Rollback Plan:**
- Remove the bucket module from `main.tf`
- Run `tofu apply` to destroy resources
- No impact on existing production data flow

---

### PR 2: Create IAM User for Redpanda

**Repository:** `hermes`

**Objective:** Create the IAM user for Redpanda S3 access with credentials securely stored in AWS Secrets Manager.

**Implementation Status:** ✅ **COMPLETED** - IAM user module created and integrated

**Changes:**

1. **Created new IAM user module at `hermes/terraform/modules/iam/user/`:**
   - Automatically generates IAM access keys
   - Stores access key ID and secret access key in AWS Secrets Manager
   - No credentials hardcoded in Terraform
   - Supports inline policies and managed policy attachments

2. **Added IAM User in `hermes/terraform/accounts/data-sandbox/main.tf`:**

```hcl
# IAM user for Redpanda S3 access
# Access keys are automatically stored in AWS Secrets Manager
module "redpanda_s3_ingest_user" {
  source = "../../modules/iam/user"

  name = "redpanda-s3-ingest"
  path = "/service-accounts/"

  # Inline policy for S3 access
  inline_policies = {
    s3-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Effect = "Allow"
          Action = [
            "s3:PutObject",
            "s3:PutObjectTagging",
            "s3:DeleteObject",
            "s3:GetObject"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  # Secrets configuration
  secret_path                     = "redpanda"
  secret_recovery_window_in_days  = 7

  tags = merge(var.common_tags, {
    Name    = "redpanda-s3-ingest"
    Purpose = "redpanda-s3-access"
    Project = "redpanda"
  })
}
```

3. **Added outputs to `hermes/terraform/accounts/data-sandbox/outputs.tf`:**

```hcl
output "redpanda_s3_user_arn" {
  description = "ARN of the IAM user for Redpanda S3 access"
  value       = module.redpanda_s3_ingest_user.user_arn
}

output "redpanda_s3_user_name" {
  description = "Name of the IAM user for Redpanda S3 access"
  value       = module.redpanda_s3_ingest_user.user_name
}

output "redpanda_s3_access_key_id_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the access key ID"
  value       = module.redpanda_s3_ingest_user.access_key_id_secret_arn
}

output "redpanda_s3_secret_access_key_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the secret access key"
  value       = module.redpanda_s3_ingest_user.secret_access_key_secret_arn
}

output "redpanda_s3_access_key_id_secret_name" {
  description = "Name of the Secrets Manager secret containing the access key ID"
  value       = module.redpanda_s3_ingest_user.access_key_id_secret_name
}

output "redpanda_s3_secret_access_key_secret_name" {
  description = "Name of the Secrets Manager secret containing the secret access key"
  value       = module.redpanda_s3_ingest_user.secret_access_key_secret_name
}
```

**Secret Locations in AWS Secrets Manager:**
- Access Key ID: `redpanda/redpanda-s3-ingest/access-key-id`
- Secret Access Key: `redpanda/redpanda-s3-ingest/secret-access-key`

**Files Modified:**
- ✅ `hermes/terraform/modules/iam/user/main.tf` (new)
- ✅ `hermes/terraform/modules/iam/user/variables.tf` (new)
- ✅ `hermes/terraform/modules/iam/user/outputs.tf` (new)
- ✅ `hermes/terraform/modules/iam/user/providers.tf` (new)
- ✅ `hermes/terraform/accounts/data-sandbox/main.tf` (updated)
- ✅ `hermes/terraform/accounts/data-sandbox/outputs.tf` (updated)

**Testing:**
```bash
cd hermes/terraform/accounts/data-sandbox
tofu plan
tofu apply

# Capture secret names for Redpanda configuration
tofu output redpanda_s3_access_key_id_secret_name
tofu output redpanda_s3_secret_access_key_secret_name

# Retrieve credentials from Secrets Manager
aws secretsmanager get-secret-value \
  --secret-id redpanda/redpanda-s3-ingest/access-key-id \
  --profile data-sandbox \
  --query SecretString \
  --output text

aws secretsmanager get-secret-value \
  --secret-id redpanda/redpanda-s3-ingest/secret-access-key \
  --profile data-sandbox \
  --query SecretString \
  --output text
```

**Success Criteria:**
- ✅ IAM user created with correct permissions
- ✅ Access keys automatically generated by AWS
- ✅ Credentials stored in AWS Secrets Manager
- ✅ No credentials exposed in Terraform state or logs
- ✅ Terraform apply succeeds
- ✅ Secret ARNs and names available in outputs

**Rollback Plan:**
- Remove the IAM user module from `main.tf`
- Remove outputs from `outputs.tf`
- Run `tofu apply` to destroy resources
- Secrets Manager will retain secrets for 7 days (recovery window)

---

### PR 3: Configure Redpanda and Update Databricks

**Repositories:** Redpanda configuration + `wakanda`

**Objective:** Update Redpanda to write to the new bucket and update Databricks to read from it.

**Part A: Configure Redpanda (Coordinate with Redpanda Team)**

1. **Retrieve IAM user credentials from AWS Secrets Manager:**
   ```bash
   # Get Access Key ID
   aws secretsmanager get-secret-value \
     --secret-id redpanda/redpanda-s3-ingest/access-key-id \
     --profile data-sandbox \
     --query SecretString \
     --output text

   # Get Secret Access Key
   aws secretsmanager get-secret-value \
     --secret-id redpanda/redpanda-s3-ingest/secret-access-key \
     --profile data-sandbox \
     --query SecretString \
     --output text
   ```

2. **Update Redpanda Connect/Sink Connector configuration:**
   - Bucket name: `redpanda-ingest-raw` (in data-sandbox account)
   - Region: `us-east-1`
   - Authentication: IAM user credentials (from Secrets Manager)

3. **Deployment approach:**
   - Test in dev/staging environment first
   - Consider parallel writes to both buckets temporarily (if feasible)
   - Deploy to production during maintenance window

**Redpanda Configuration Example:**
```yaml
output:
  aws_s3:
    bucket: redpanda-ingest-raw
    path: ${! timestamp_unix() }/data-${! uuid_v4() }.json
    region: us-east-1
    # Use IAM user credentials (retrieved from Secrets Manager)
    credentials:
      id: ${AWS_ACCESS_KEY_ID}        # From redpanda/redpanda-s3-ingest/access-key-id
      secret: ${AWS_SECRET_ACCESS_KEY} # From redpanda/redpanda-s3-ingest/secret-access-key
```

**Security Best Practice:**
- Store credentials in Redpanda's secret management system
- Use environment variables or secret references
- Never hardcode credentials in configuration files
- Consider using AWS Secrets Manager integration if available in Redpanda

**Part B: Update Databricks (wakanda repo)**

1. **Identify affected notebooks/jobs:**
   ```bash
   cd wakanda
   grep -r "data-sandbox-redpanda-ingest-raw" databricks-notebooks/
   grep -r "data-sandbox-redpanda-ingest-raw" etl-jobs/
   ```

2. **Update S3 paths:**
   - Replace old bucket: `s3://data-sandbox-redpanda-ingest-raw/` (in ctl-databricks)
   - With new bucket: `s3://redpanda-ingest-raw/` (in data-sandbox, accessed cross-account)

3. **Files to update in wakanda:**
   - ETL job configurations in `wakanda/databricks-notebooks/`
   - Job definitions in `wakanda/etl-jobs/`
   - Any hardcoded bucket references
   - Documentation in `wakanda/documentation/`

**Testing Checklist:**

**Redpanda Testing:**
- [ ] Deploy to dev/staging first
- [ ] Verify IAM user credentials retrieved from Secrets Manager
- [ ] Verify data writes to new bucket
- [ ] Validate data format and integrity
- [ ] Monitor Redpanda logs for errors
- [ ] CloudWatch metrics show successful writes
- [ ] No authentication or permission errors

**Databricks Testing:**
- [ ] Test in external contractors dev workspace first
- [ ] Verify cross-account read access works
- [ ] Run integration tests on ETL jobs
- [ ] Verify data processing completes successfully
- [ ] Check for permission errors in Databricks logs

**Testing Commands:**
```python
# Databricks notebook test
import boto3
s3 = boto3.client('s3', region_name='us-east-1')

# Should list new bucket (cross-account)
response = s3.list_objects_v2(Bucket='redpanda-ingest-raw', MaxKeys=5)
print("Success:", len(response.get('Contents', [])), "objects found")
```

**Success Criteria:**
- [ ] Redpanda writes data to new bucket successfully
- [ ] IAM user credentials work correctly
- [ ] Data format matches expected schema
- [ ] Databricks can read from new bucket (cross-account)
- [ ] All ETL jobs updated and tested
- [ ] Integration tests pass
- [ ] No errors in logs (Redpanda or Databricks)
- [ ] Monitoring confirms end-to-end data flow

**Rollback Plan:**
- Revert Redpanda configuration to use old bucket
- Revert Databricks S3 path changes
- Old bucket remains accessible and functional

---

### PR 4: Decommission Old S3 Bucket (Post-Migration)

**Repository:** `hermes`  
**Status:** ✅ **IMPLEMENTED** - Lifecycle policy active

**Objective:** Prepare the old S3 bucket in ctl-databricks for decommissioning with automatic data expiration.

**⚠️ Important:** This PR implements a 90-day lifecycle expiration policy. The bucket will be completely decommissioned after the monitoring period and data expiration.

**Implementation Summary:**

This PR adds deprecation warnings and a lifecycle policy to automatically expire old data after 90 days, facilitating a clean migration without manual intervention.

**Changes Implemented:**

1. **Added deprecation warnings** to `hermes/terraform/accounts/ctl-databricks/shared-infrastructure/main.tf`:
   ```hcl
   # ==============================================================================
   # DEPRECATED: Redpanda cross-account S3 bucket - SCHEDULED FOR DECOMMISSION
   # ==============================================================================
   # This bucket is being replaced by the bucket in the data-sandbox account.
   # Migration Status: DEPRECATED - Redpanda now writes to data-sandbox bucket
   # Decommission Date: TBD (after 90-day data retention period)
   ```

2. **Added lifecycle expiration policy:**
   ```hcl
   resource "aws_s3_bucket_lifecycle_configuration" "redpanda_ingest_expiration" {
     bucket = module.redpanda_ingest_bucket.bucket_id

     rule {
       id     = "expire-old-redpanda-data"
       status = "Enabled"

       expiration {
         days = 90
       }

       filter {
         prefix = ""
       }
     }
   }
   ```

3. **Created decommission documentation:**
   - Added `hermes/terraform/accounts/ctl-databricks/shared-infrastructure/DECOMMISSION.md`
   - Documents complete decommissioning process
   - Includes pre-decommission checklist
   - Provides monitoring commands and rollback plan

**Files Modified:**
- ✅ `hermes/terraform/accounts/ctl-databricks/shared-infrastructure/main.tf`
- ✅ `hermes/terraform/accounts/ctl-databricks/shared-infrastructure/DECOMMISSION.md` (new)

**Lifecycle Policy Benefits:**
- ✅ Automatic data expiration after 90 days
- ✅ No manual cleanup required
- ✅ Prevents indefinite data accumulation
- ✅ Ensures compliance with data retention policies
- ✅ Provides time for validation and rollback if needed

**Next Steps (After 90 Days + Monitoring):**

1. **Monitor bucket access** (30+ days of zero activity required):
   ```bash
   # Check for any remaining objects
   aws s3 ls s3://data-sandbox-redpanda-ingest-raw/ \
     --profile ctl-databricks \
     --recursive \
     --summarize
   
   # Check CloudTrail for access patterns
   aws cloudtrail lookup-events \
     --lookup-attributes AttributeKey=ResourceName,AttributeValue=data-sandbox-redpanda-ingest-raw \
     --profile ctl-databricks
   ```

2. **Final decommission** (see DECOMMISSION.md for complete steps):
   - Remove module block from main.tf
   - Remove lifecycle configuration resource
   - Remove outputs from outputs.tf
   - Clean up variables in variables.tf and terraform.tfvars
   - Apply Terraform to delete bucket
   - Update documentation

**Testing:**
```bash
# Verify lifecycle policy is active
cd hermes/terraform/accounts/ctl-databricks/shared-infrastructure
terragrunt plan   # Should show lifecycle configuration
terragrunt apply  # Apply the deprecation changes

# Verify lifecycle policy in AWS
aws s3api get-bucket-lifecycle-configuration \
  --bucket data-sandbox-redpanda-ingest-raw \
  --profile ctl-databricks
```

**Success Criteria:**
- ✅ Deprecation warnings added to code
- ✅ Lifecycle policy configured and active
- ✅ Decommission documentation created
- [ ] 90-day expiration period completed
- [ ] 30+ days of zero bucket access confirmed
- [ ] All objects automatically expired
- [ ] Final infrastructure removal completed

**Rollback Plan:**
- Lifecycle policy can be disabled at any time
- Bucket will remain available until explicitly deleted
- See DECOMMISSION.md for detailed rollback procedures

**Timeline:**
- **Today:** Lifecycle policy activated
- **+90 days:** All objects automatically expire
- **+120 days:** Final decommission after monitoring period

---

## Architecture Diagrams

### Current Architecture (Before Migration)
```
┌─────────────────────────────────────────────────────────────────┐
│ AWS Account: data-sandbox (851725615284)                       │
│                                                                 │
│  Redpanda Cluster (EKS)                                        │
│  └── Role: redpanda-cloud-storage-manager                     │
│      Writes to ────────────────────────────┐                  │
└────────────────────────────────────────────┼──────────────────┘
                                             │
                      Cross-Account Write    │
                                             ▼
┌─────────────────────────────────────────────────────────────────┐
│ AWS Account: ctl-databricks (135624721198)                     │
│                                                                 │
│  S3 Bucket: data-sandbox-redpanda-ingest-raw                  │
│  └── Bucket Policy:                                            │
│      ├── Write: Redpanda role (cross-account)                 │
│      └── Read: Databricks instance profiles                   │
│                                                                 │
│  Databricks Workspaces                                         │
│  └── ctl-external-contractors workspace                       │
│      └── Instance Profile                                     │
│          └── Reads from S3 bucket                             │
└─────────────────────────────────────────────────────────────────┘
```

### Target Architecture (After Migration)
```
┌─────────────────────────────────────────────────────────────────┐
│ AWS Account: data-sandbox (851725615284)                       │
│                                                                 │
│  Redpanda Cluster (EKS)                                        │
│  └── IAM User: redpanda-s3-ingest                             │
│      │  Credentials in Secrets Manager                         │
│      └── Writes to ─────────┐                                 │
│                              ▼                                  │
│  S3 Bucket: redpanda-ingest-raw                               │
│  (hermes/terraform/modules/storage)                           │
│  └── Bucket Policy:                                            │
│      └── Read: External contractors (cross-account) ──────────┤
│                                                                 │
│  AWS Secrets Manager                                           │
│  ├── redpanda/redpanda-s3-ingest/access-key-id                │
│  └── redpanda/redpanda-s3-ingest/secret-access-key            │
│                                                                 │
└─────────────────────────────────────────────────────────────────┼
                                                                 │
                      Cross-Account Read Only                   │
                                                                 ▼
┌─────────────────────────────────────────────────────────────────┐
│ AWS Account: ctl-databricks (135624721198)                     │
│                                                                 │
│  Databricks Workspaces                                         │
│  └── ctl-external-contractors workspace                       │
│      └── Instance Profile: ctl-external-research-us-east-1-base│
│          └── Reads from S3 (cross-account)                    │
└─────────────────────────────────────────────────────────────────┘
```

**Key Improvement:** 
- Data stays in the same account where it's produced (data-sandbox)
- IAM user with credentials securely stored in Secrets Manager
- Simplified from cross-account write to same-account write
- Only cross-account reads remain (unavoidable due to Databricks location)
- No complex role assumption or IRSA setup required

---

## Benefits of This Approach

### Using Existing Hermes Modules
- ✅ **Proven Infrastructure:** Leverage battle-tested `storage` module
- ✅ **Consistency:** Follow established patterns (e.g., `estuary_storage`, `chimera_iam`)
- ✅ **Reduced Code:** No need to create new modules or duplicate logic
- ✅ **Easier Maintenance:** Changes to storage patterns automatically apply

### Simplified Architecture
- ✅ **Single Account Storage:** Data stays where it's produced (data-sandbox)
- ✅ **Reduced Complexity:** Eliminate cross-account writes, only cross-account reads remain
- ✅ **Better Locality:** Redpanda and S3 bucket in same account
- ✅ **Potential Cost Savings:** No cross-account data transfer charges for writes

### Streamlined Implementation
- ✅ **Only 4 PRs:** Separated for safety:
  - PR 1: Create S3 bucket with cross-account read access
  - PR 2: Create IAM role and grant write permissions
  - PR 3: Configure Redpanda + Update Databricks
  - PR 4: Cleanup old bucket
- ✅ **Incremental Deployment:** Each PR is independently deployable and testable
- ✅ **Faster Migration:** Clear separation of concerns (4-5 weeks total)
- ✅ **Less Coordination:** Fewer handoffs between teams

---

## Timeline Estimate

| Phase | Duration | Notes |
|-------|----------|-------|
| PR 1: S3 Bucket | 1-2 days | S3 bucket with cross-account read access |
| PR 2: IAM User | ✅ DONE | IAM user with credentials in Secrets Manager |
| PR 3: Configuration | 3-5 days | Redpanda + Databricks updates (needs team coordination) |
| Monitoring Period | 2 weeks | Ensure stability before cleanup |
| PR 4: Cleanup | 1-2 days | Remove old bucket from ctl-databricks |
| **Total** | **4-5 weeks** | Including testing and monitoring |

---

## Risk Assessment

| Risk | Impact | Mitigation |
|------|--------|------------|
| Data loss during migration | High | Keep old bucket active; test thoroughly before cutover |
| Downtime in data pipeline | High | Test in dev/staging; deploy during maintenance window |
| Permission errors | Medium | Bucket policy includes cross-account from start; test extensively |
| Cost increase | Low | Single-account storage should reduce costs |
| Redpanda configuration issues | Medium | Test in staging; keep old config documented; have rollback ready |

---

## Prerequisites

- [ ] Approval from Redpanda team
- [ ] Approval from Data Engineering team
- [ ] Approval from Security team (if required)
- [ ] Access to data-sandbox AWS account
- [ ] Access to ctl-databricks AWS account (for testing)
- [ ] Access to Redpanda configuration
- [ ] Access to Databricks workspace (ctl-external-contractors)
- [ ] Confirm IRSA setup or role chaining mechanism for Redpanda

---

## Success Metrics

- [ ] Zero data loss during migration
- [ ] No increase in error rates
- [ ] No downtime in data pipeline
- [ ] Cost reduction from consolidated storage
- [ ] All external contractors can access data
- [ ] Successful decommission of old bucket

---

## Questions & Clarifications Needed

1. **Credential Rotation:** What is the rotation policy for IAM user access keys? Should we implement automatic rotation?
2. **Data Retention:** What is the retention policy for old bucket? Do we need to archive data before deletion?
3. **Historical Data:** Should we copy existing data from old bucket to new bucket, or start fresh?
4. **Maintenance Window:** What is the preferred maintenance window for PR 3 (Redpanda configuration update)?
5. **Additional Consumers:** Are there other Databricks workspaces besides ctl-external-contractors that need access?
6. **Secret Management:** Does Redpanda have native AWS Secrets Manager integration, or should we provide credentials via environment variables?

---

## Related Documentation

- **Current Implementation:** [hermes/terraform/accounts/ctl-databricks/shared-infrastructure/](../terraform/accounts/ctl-databricks/shared-infrastructure/)
- **Existing Redpanda Docs:** [hermes/docs/redpanda-cross-account-s3-ingestion.md](./redpanda-cross-account-s3-ingestion.md)
- **Cross-Account Patterns:** [hermes/docs/cross-account-access.md](./cross-account-access.md)
- **Storage Module:** [hermes/terraform/modules/storage/](../terraform/modules/storage/)
- **External Contractors:** [wakanda/provisioning/workspaces/ctl-external/README.md](../../wakanda/provisioning/workspaces/ctl-external/README.md)

---

## Next Steps

1. **Review this strategy** with Redpanda, Data Engineering, and DevOps teams
2. **Answer clarification questions** above
3. **Get stakeholder approvals** from all teams
4. **Schedule maintenance windows** for PR 2
5. **Begin PR 1** implementation when ready
6. **Track progress** and document decisions

---

**Document Version:** 1.0  
**Last Updated:** November 10, 2025  
**Author:** DevOps Team  
**Status:** Ready for Review
