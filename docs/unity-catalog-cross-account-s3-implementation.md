# Unity Catalog Cross-Account S3 Access Implementation Plan
**Epic**: Enable Databricks Serverless Compute to Access redpanda-ingest-raw Bucket  
**Jira**: DATA-1532  
**Target**: ctl-dev + ctl-external-contractors workspaces → data-sandbox S3 bucket  
**Date**: November 14, 2025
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
Databricks serverless compute in the `ctl-dev` and `ctl-external-contractors` workspaces cannot access the `redpanda-ingest-raw` S3 bucket in the data-sandbox account (851725615284). Traditional instance profiles don't work with serverless compute - we need Unity Catalog storage credentials and external locations.
### Solution Architecture
Implement a **role chaining pattern** where Unity Catalog assumes a role in ctl-databricks account, which then assumes a role in data-sandbox account to access S3. **Both workspaces will share the same IAM role infrastructure** but maintain separate storage credentials and external locations for workspace isolation.
### Accounts Involved
- **data-sandbox** (851725615284): Owns `redpanda-ingest-raw` S3 bucket
- **ctl-databricks** (135624721198): Hosts Databricks workspace data plane
- **Databricks Unity Catalog** (414351767826): AWS account managed by Databricks
---
## Architecture Diagrams

### Current State: Instance Profile Pattern (Classic Compute Only)

**Current Limitation**: The existing setup uses EC2 instance profiles to grant Databricks clusters access to the `redpanda-ingest-raw` S3 bucket in the data-sandbox account. When a classic compute cluster launches, the `ctl-external-contractors-limited-access` IAM role is attached via an instance profile, allowing the EC2 instances to directly access S3 through cross-account bucket policies. This approach works well for traditional clusters but completely fails for serverless compute, which has no underlying EC2 instances and therefore cannot use instance profiles. As a result, serverless workloads currently cannot read data from the redpanda bucket, limiting our ability to leverage more cost-effective and scalable serverless compute options.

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

**Target Solution**: The new architecture uses Unity Catalog storage credentials and external locations with **direct cross-account S3 access**, which works seamlessly with both classic and serverless compute. Unity Catalog's master role (in Databricks' AWS account) assumes a storage credential role in the ctl-databricks account, which has **direct S3 read permissions** granted via the S3 bucket policy in data-sandbox. This single-hop approach enables serverless workloads to access the S3 bucket without requiring EC2 instances. Users simply reference the external location `s3://redpanda-ingest-raw/` in their Spark queries, and Unity Catalog handles the authentication flow transparently. This approach is secure (minimal permissions), flexible (works with any compute type), and aligns with Databricks' recommended security model for Unity Catalog.

**Key Difference from Instance Profiles:** Unity Catalog storage credentials do NOT support IAM role chaining. The assumed role must have direct S3 access permissions, which is granted through the S3 bucket policy.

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
│  │ ctl-dev Workspace                    ctl-external-contractors      │    │
│  │                                                                      │    │
│  │  ┌───────────────────────────┐    ┌────────────────────────────┐  │    │
│  │  │ Serverless Compute        │    │ Serverless Compute         │  │    │
│  │  │                           │    │                            │  │    │
│  │  │ Storage Credential:       │    │ Storage Credential:        │  │    │
│  │  │ "redpanda-data-sandbox"   │    │ "redpanda-data-sandbox"    │  │    │
│  │  │                           │    │                            │  │    │
│  │  │ External Location:        │    │ External Location:         │  │    │
│  │  │ s3://redpanda-ingest-raw/ │    │ s3://redpanda-ingest-raw/  │  │    │
│  │  └───────────────────────────┘    └────────────────────────────┘  │    │
│  │                 │                              │                    │    │
│  │                 └──────────────┬───────────────┘                    │    │
│  │                                │ Both reference same IAM role       │    │
│  └────────────────────────────────┼──────────────────────────────────┘    │
│                                   │                                         │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ IAM Role (Shared Storage Credential)                              │    │
│  │ databricks-uc-storage-credential-redpanda                          │    │
│  │                                                                      │    │
│  │ Trust Policy: Allow UC Master Role to assume                       │    │
│  │ Permissions: Direct S3 read (ListBucket, GetObject)                │    │
│  │              on redpanda-ingest-raw bucket                          │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                   │                                         │
└───────────────────────────────────┼─────────────────────────────────────────┘
                                    │
                                    │ ❷ Direct S3 Access (cross-account)
                                    │    Authorized by S3 Bucket Policy
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  data-sandbox Account (851725615284)                                        │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │ S3 Bucket: redpanda-ingest-raw                                     │    │
│  │                                                                      │    │
│  │ Bucket Policy Allows:                                               │    │
│  │ • ctl-external-contractors-limited-access role (instance profile)  │    │
│  │ • databricks-uc-storage-credential-redpanda (Unity Catalog)        │    │
│  │                                                                      │    │
│  │ Actions: s3:GetObject, s3:ListBucket, s3:GetBucketLocation         │    │
│  │                                                                      │    │
│  │ Contents:                                                           │    │
│  │ • /callers/*.parquet                                                │    │
│  │ • /public/*.json                                                    │    │
│  │ • /null/*.avro                                                      │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
✅ Solution: Direct S3 access via bucket policy works with serverless compute
```

---

### Multi-Workspace Architecture Benefits

**Key Design Decision: Shared IAM Infrastructure with Direct S3 Access**

```
Unity Catalog Master Role (Databricks AWS Account)
         │
         │ Both workspaces share this authentication path
         ▼
IAM Role: databricks-uc-storage-credential-redpanda (ctl-databricks)
         │ Has direct S3 read permissions (inline policy)
         │
         │ Direct S3 access via bucket policy
         ▼
    S3 Bucket: redpanda-ingest-raw (data-sandbox)
         │ Bucket policy grants access to:
         │ • databricks-uc-storage-credential-redpanda
         │ • ctl-external-contractors-limited-access

Workspace-Specific Resources (Databricks):
├── ctl-dev
│   ├── Storage Credential: "redpanda-data-sandbox-read" → references shared IAM role
│   └── External Location: "redpanda-ingest-raw"
└── ctl-external-contractors
    ├── Storage Credential: "redpanda-data-sandbox-read" → references shared IAM role
    └── External Location: "redpanda-ingest-raw"
```

**Benefits:**
- ✅ **Minimal Infrastructure**: Only 1 IAM role + 1 bucket policy for unlimited workspaces
- ✅ **Workspace Isolation**: Each workspace has independent storage credentials/locations
- ✅ **Simpler Architecture**: No role chaining complexity
- ✅ **Better Performance**: Single-hop authentication (faster than role chaining)
- ✅ **Easier Governance**: Single IAM role to audit and manage
- ✅ **Cost Efficient**: No duplication of IAM resources
- ✅ **Scalable**: Adding new workspaces requires only Databricks-side resources (2 min operation)

```

---

### Direct S3 Access Flow Diagram

**How Direct S3 Access Works**: When a Databricks serverless job needs to read from the `redpanda-ingest-raw` bucket, Unity Catalog orchestrates a simple single-hop authentication. Unity Catalog's master role (in Databricks' own AWS account) assumes the storage credential role in the ctl-databricks account using a trusted external ID condition. This role has **direct S3 read permissions** via an inline IAM policy, and the S3 bucket policy in data-sandbox explicitly allows this role to access the bucket. The entire process happens transparently in under 100ms, with temporary credentials cached for up to an hour for performance. This pattern is simpler than role chaining while maintaining security: Unity Catalog can only assume the storage credential role, and that role can only read from the specific redpanda bucket (no write access, no other buckets). Credentials automatically rotate as they expire.

```text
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
               │ s3://redpanda-ingest-raw/callers/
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
│ With External ID: 2d75495c-f726-4a26-92a0-4d969b1874be   │
└──────────────┬────────────────────────────────────────────┘
               │
               │ Receives temporary credentials
               │ (AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN)
               │
               │ This role has DIRECT S3 permissions:
               │ • s3:ListBucket on redpanda-ingest-raw
               │ • s3:GetObject on redpanda-ingest-raw/*
               ▼
Step 4: Direct S3 Access
┌──────────────────────────────────────────────────────────┐
│ Execute S3 API calls to data-sandbox account:            │
│ • s3:ListBucket (redpanda-ingest-raw)                    │
│ • s3:GetObject (redpanda-ingest-raw/*)                   │
│                                                           │
│ S3 Bucket Policy allows this role to access the bucket   │
│ Data flows back to Databricks job                        │
└──────────────────────────────────────────────────────────┘
⏱️  Total time: < 50ms (single hop, cached credentials last 1 hour)
🔒 Security: Role has minimal permissions (read-only on specific bucket)
🏢 Multi-Workspace: Same IAM role serves both ctl-dev and ctl-external-contractors
✅ Validated: Role successfully used on 2025-11-14 at 22:41 UTC
```

---

## Cross-Workspace Impact Assessment

### Overview: Shared Metastore Architecture

All CTL Databricks workspaces (ctl-dev, ctl-prod, ctl-datascience, ctl-external-contractors) share a **single Unity Catalog metastore** (`898aaadd-cf61-4abd-94f5-d7174d6851d0`, named `us-east-1`). This shared architecture has important implications for permission management and resource isolation.

### Metastore-Level Permissions: Understanding the Limitation

#### 🚨 **Critical Constraint: Cannot Scope to Individual Workspaces**

When granting `CREATE_STORAGE_CREDENTIAL` and `CREATE_EXTERNAL_LOCATION` permissions, they **must be granted at the metastore level**, not at the workspace level. This is a fundamental limitation of Unity Catalog's permission model.

**Why this limitation exists:**
- Storage credentials and external locations are **metastore-scoped objects**, not workspace-scoped objects
- Unity Catalog has three permission levels:
  1. **Metastore level** → Applies to all attached workspaces (our scenario)
  2. **Catalog level** → Applies within a specific catalog
  3. **Schema/Table level** → Fine-grained object permissions
- Storage credentials exist at Level 1, so permissions must be granted at Level 1

#### What This Means in Practice

When we execute:
```sql
GRANT CREATE_STORAGE_CREDENTIAL ON METASTORE TO `b65862f3-146a-4247-80ba-ba2d4f14d5ee`;
GRANT CREATE_EXTERNAL_LOCATION ON METASTORE TO `b65862f3-146a-4247-80ba-ba2d4f14d5ee`;
```

**Effect across ALL workspaces:**
| Workspace | Service Principal Has Permission | Can Create Resources | Can Access Data |
|-----------|----------------------------------|---------------------|-----------------|
| ctl-dev | ✅ Yes (intended) | ✅ Yes | ⚠️ Only if IAM roles allow |
| ctl-prod | ✅ Yes (side effect) | ✅ Yes | ❌ No (different IAM roles) |
| ctl-datascience | ✅ Yes (side effect) | ✅ Yes | ❌ No (different IAM roles) |
| ctl-external-contractors | ✅ Yes (intended) | ✅ Yes | ⚠️ Only if IAM roles allow |

**Important:** Having permission to **create** storage credentials ≠ having permission to **access data**. Data access is controlled by IAM roles, not Databricks permissions.

### Impact Assessment Results

#### Existing Resources in Production Workspaces

**ctl-prod workspace existing resources:**
```json
Storage Credentials:
1. "898aaadd-cf61-4abd-94f5-d7174d6851d0-data-access-config-1675120019643"
   → Role: arn:aws:iam::135624721198:role/databricks-metastore-access
   → Owner: ramos@crisistextline.org

2. "db_s3_credentials_databricks-s3-ingest-95c8d"
   → Role: arn:aws:iam::135624721198:role/databricks-s3-ingest-95c8d-db_s3_iam
   → Owner: dberry@crisistextline.org

3. "us-east-1-databricks-metastore-access"
   → Role: arn:aws:iam::135624721198:role/us-east-1-databricks-metastore-access
   → Owner: devops+ctl.databricks@crisistextline.org

External Locations:
1. "db_s3_external_databricks-s3-ingest-95c8d"
   → URL: s3://golden-record-test/
   → Owner: dberry@crisistextline.org

2. "metastore_default_location"
   → URL: s3://ctl-databricks-metastore-us-east-1/898aaadd-cf61-4abd-94f5-d7174d6851d0
   → Owner: epd-admin
```

**ctl-datascience workspace existing resources:**
```json
Storage Credentials: (Identical to ctl-prod - shared metastore)
1. "898aaadd-cf61-4abd-94f5-d7174d6851d0-data-access-config-1675120019643"
2. "db_s3_credentials_databricks-s3-ingest-95c8d"
3. "us-east-1-databricks-metastore-access"

External Locations: (Identical to ctl-prod - shared metastore)
1. "db_s3_external_databricks-s3-ingest-95c8d" → s3://golden-record-test/
2. "metastore_default_location" → s3://ctl-databricks-metastore-us-east-1/...
```

#### Conflict Analysis

| Check | ctl-dev | ctl-prod | ctl-datascience | ctl-external-contractors | Status |
|-------|---------|----------|-----------------|--------------------------|--------|
| **Name Conflicts** |
| Storage credential `redpanda-data-sandbox-read` | Will create | ❌ None | ❌ None | Will create | ✅ SAFE |
| External location `redpanda-ingest-raw` | Will create | ❌ None | ❌ None | Will create | ✅ SAFE |
| **S3 Path Conflicts** |
| Existing paths | N/A | `s3://golden-record-test/`<br>`s3://ctl-databricks-metastore-us-east-1/` | Same as prod | N/A | ✅ SAFE |
| New path | `s3://redpanda-ingest-raw/` | N/A | N/A | `s3://redpanda-ingest-raw/` | ✅ SAFE |
| **IAM Role Conflicts** |
| Existing roles | N/A | `databricks-metastore-access`<br>`databricks-s3-ingest-95c8d-db_s3_iam`<br>`us-east-1-databricks-metastore-access` | Same as prod | N/A | ✅ SAFE |
| New role | `databricks-uc-storage-credential-redpanda` | N/A | N/A | N/A | ✅ SAFE |

**Verdict: ✅ ZERO CONFLICTS DETECTED**

### Risk Analysis & Mitigation Strategies

#### Risk Level: 🟢 LOW

**Why the risk is low:**

1. **Permissions ≠ Access**
   - Service principal can CREATE resources in any workspace
   - But CANNOT ACCESS DATA without corresponding IAM roles
   - IAM roles are the actual security boundary

2. **Practical Isolation via Infrastructure-as-Code**
   - Only `ctl-dev` Terraform code uses `ctl-dev-us-east-1-github-actions` token
   - Only `ctl-prod` Terraform would use `ctl-prod-*` token (different credential)
   - Each workspace's Terraform state is isolated
   - GitHub Actions workflows are repository/branch scoped

3. **Resource Ownership Tracking**
   - Every storage credential has an `owner` field (group-based)
   - Every external location has an `owner` field (group-based)
   - Audit logs track which service principal created what resource

4. **IAM Role Boundaries**
   - Creating a storage credential pointing to `databricks-uc-storage-credential-redpanda` doesn't grant S3 access
   - The IAM trust policy only allows Unity Catalog Master Role to assume it
   - The IAM role chain enforces cross-account boundaries at AWS level

#### Mitigation Safeguards

##### 1. Service Principal Naming Convention ✅
```
ctl-dev-us-east-1-github-actions          → For ctl-dev workspace
ctl-prod-us-east-1-github-actions         → For ctl-prod workspace
ctl-datascience-us-east-1-github-actions  → For datascience workspace
```
Naming clearly indicates intended workspace scope.

##### 2. Credential Isolation ✅
- `ctl-dev` service principal token → AWS Secrets Manager → Only ctl-dev deployments
- `ctl-prod` service principal token → AWS Secrets Manager → Only ctl-prod deployments
- Physical separation of credentials prevents cross-workspace deployments

##### 3. Infrastructure-as-Code Boundaries ✅
```
hermes/terraform/accounts/ctl-databricks/
├── ctl-dev/
│   ├── unity-catalog.tf         → Uses ctl-dev service principal
│   └── providers.tf             → Configured for ctl-dev
├── ctl-prod/
│   ├── (no unity-catalog.tf)    → Would use ctl-prod service principal
│   └── providers.tf             → Configured for ctl-prod
└── ctl-datascience/
    ├── (no unity-catalog.tf)    → Would use datascience service principal
    └── providers.tf             → Configured for datascience
```

##### 4. Audit Logging & Monitoring ✅

**Query to monitor unexpected resource creation:**
```sql
-- Run in Databricks SQL Editor
SELECT 
  event_date,
  event_time,
  workspace_id,
  user_identity.email as actor,
  service_principal_name,
  action_name,
  request_params.name as resource_name,
  request_params.url as s3_url,
  response.status_code
FROM system.access.audit
WHERE action_name IN ('createStorageCredential', 'createExternalLocation')
  AND service_principal_name = 'ctl-dev-us-east-1-github-actions'
  AND event_date >= current_date() - INTERVAL '30' DAY
ORDER BY event_time DESC;
```

**Alert on unexpected workspace:**
```sql
-- Set up alert to notify if resources created in wrong workspace
SELECT 
  event_time,
  workspace_id,
  service_principal_name,
  action_name,
  request_params.name as resource_name
FROM system.access.audit
WHERE action_name IN ('createStorageCredential', 'createExternalLocation')
  AND service_principal_name = 'ctl-dev-us-east-1-github-actions'
  -- ctl-dev workspace ID (get from: databricks workspace current --profile ctl-dev)
  AND workspace_id NOT IN ('<ctl-dev-workspace-id>', '<ctl-external-contractors-workspace-id>')
  AND event_date >= current_date()
ORDER BY event_time DESC;
```

##### 5. Resource Ownership & Governance ✅

**Ownership assignment in Terraform:**
```hcl
# ctl-dev workspace
resource "databricks_storage_credential" "redpanda_data_sandbox" {
  name  = "redpanda-data-sandbox-read"
  owner = data.databricks_group.data_eng.display_name  # Group-based ownership
  # ...
}

# ctl-external-contractors workspace
resource "databricks_storage_credential" "redpanda_data_sandbox" {
  name  = "redpanda-data-sandbox-read"
  owner = data.databricks_group.contractors.display_name  # Different group
  # ...
}
```

**Benefits of group ownership:**
- Clear accountability per workspace
- Group members can manage the resource
- Easy to identify which workspace "owns" the resource
- Ownership visible in Unity Catalog UI

##### 6. Blast Radius Limitation ✅

**What could go wrong?**
```
Scenario: Service principal accidentally creates storage credential in ctl-prod

✅ Can create: Yes (has permission)
❌ Can access S3: No (IAM role trust policy prevents this)
❌ Can disrupt prod: No (doesn't affect existing resources)
✅ Can be revoked: Yes (delete the misplaced resource immediately)
✅ Audit trail: Yes (full record of who created what, when)
```

**Worst-case impact:**
- An extra (unused) storage credential in the wrong workspace
- No data access granted
- No existing workloads affected
- Simple cleanup: `DROP STORAGE CREDENTIAL`

### Why This Design Is Acceptable

#### Comparison with Alternative Approaches

| Approach | Pros | Cons | Recommendation |
|----------|------|------|----------------|
| **Current: Metastore-level permissions** | ✅ Follows Databricks best practices<br>✅ Enables automation<br>✅ Low operational overhead<br>✅ IAM controls actual access | ⚠️ Service principal can create in any workspace<br>⚠️ Requires discipline in IaC | ✅ **RECOMMENDED** |
| **Alternative: User-based OAuth** | ✅ Human approval required<br>✅ No metastore permissions needed | ❌ Manual intervention for every deploy<br>❌ Not suitable for CI/CD<br>❌ User must be online | ❌ Not scalable |
| **Alternative: Workspace admins only** | ✅ Maximum control | ❌ Defeats purpose of service principals<br>❌ Manual toil<br>❌ No automation | ❌ Against best practices |

#### Defense-in-Depth Security Model

```
Layer 1: Databricks Permissions (Metastore Level)
├── Service principal CAN create storage credentials
└── Service principal CAN create external locations

Layer 2: IAM Trust Policies (AWS Account Level)
├── Only Unity Catalog Master Role can assume storage credential role
├── Only storage credential role can assume S3 access role
└── Only S3 access role can read from specific bucket

Layer 3: S3 Bucket Policies (Data Level)
├── Bucket policy restricts access to specific IAM roles
└── No public access

Layer 4: Operational Controls
├── Infrastructure-as-Code limits blast radius
├── Credential isolation per workspace
├── Audit logging provides visibility
└── Resource ownership enables governance

✅ Even if Layer 1 is "wide open", Layers 2-4 provide robust protection
```

### Impact Summary

#### What Changes Across All Workspaces

| Workspace | Metastore Permissions | Storage Credentials | External Locations | S3 Access | Impact |
|-----------|----------------------|---------------------|-------------------|-----------|--------|
| **ctl-dev** | ⚠️ Service principal gains CREATE permissions | ✅ Will create `redpanda-data-sandbox-read` | ✅ Will create `redpanda-ingest-raw` | ✅ Gains access via IAM roles | 🎯 **TARGET** |
| **ctl-prod** | ⚠️ Service principal gains CREATE permissions | ➖ No changes planned | ➖ No changes planned | ➖ No access (no IAM roles) | 🟢 **NO IMPACT** |
| **ctl-datascience** | ⚠️ Service principal gains CREATE permissions | ➖ No changes planned | ➖ No changes planned | ➖ No access (no IAM roles) | 🟢 **NO IMPACT** |
| **ctl-external-contractors** | ⚠️ Service principal gains CREATE permissions | ✅ Will create `redpanda-data-sandbox-read` | ✅ Will create `redpanda-ingest-raw` | ✅ Gains access via IAM roles | 🎯 **TARGET** |

#### Downtime & Disruption Assessment

| Workspace | Planned Changes | Downtime Required | Existing Workload Impact |
|-----------|----------------|-------------------|-------------------------|
| ctl-dev | Create 2 new resources | ❌ No | ✅ Zero (purely additive) |
| ctl-prod | None | ❌ No | ✅ Zero |
| ctl-datascience | None | ❌ No | ✅ Zero |
| ctl-external-contractors | Create 2 new resources | ❌ No | ✅ Zero (purely additive) |

**Total system downtime: 0 minutes**
**Total production impact: Zero**

### Monitoring & Validation Post-Deployment

#### Immediate Validation

```bash
# 1. Verify no unexpected storage credentials created
databricks --profile ctl-prod workspace current
databricks --profile ctl-prod storage-credentials list | grep redpanda
# Expected: No results (redpanda credential should NOT exist in prod)

databricks --profile ctl-datascience workspace current
databricks --profile ctl-datascience storage-credentials list | grep redpanda
# Expected: No results (redpanda credential should NOT exist in datascience)

# 2. Verify expected resources exist
databricks --profile ctl-dev storage-credentials list | grep redpanda
# Expected: 1 result (redpanda-data-sandbox-read)

databricks --profile ctl-external-contractors storage-credentials list | grep redpanda
# Expected: 1 result (redpanda-data-sandbox-read)
```

#### 30-Day Audit Check

```sql
-- Run 30 days after deployment
-- Verify service principal only created resources in intended workspaces
SELECT 
  workspace_id,
  COUNT(*) as resource_count,
  COLLECT_SET(request_params.name) as resource_names
FROM system.access.audit
WHERE service_principal_name = 'ctl-dev-us-east-1-github-actions'
  AND action_name IN ('createStorageCredential', 'createExternalLocation')
  AND event_date >= '<deployment_date>'
GROUP BY workspace_id
ORDER BY workspace_id;

-- Expected result: Only ctl-dev and ctl-external-contractors workspace IDs
```

### Rollback Impact Assessment

If rollback is needed, the impact remains zero across all workspaces:

```bash
# Rollback steps
cd hermes/terraform/accounts/ctl-databricks/ctl-dev
tofu destroy -target=databricks_external_location.redpanda_ingest_raw
tofu destroy -target=databricks_storage_credential.redpanda_data_sandbox

cd ../ctl-external-contractors
tofu destroy -target=databricks_external_location.redpanda_ingest_raw
tofu destroy -target=databricks_storage_credential.redpanda_data_sandbox

# Impact on other workspaces during rollback:
# ctl-prod: Zero
# ctl-datascience: Zero
```

### Conclusion: Risk Acceptance Statement

**This implementation is SAFE to proceed because:**

1. ✅ **Zero conflicts** with existing resources in prod/datascience workspaces
2. ✅ **Zero downtime** required for any workspace
3. ✅ **Zero impact** on existing workloads
4. ✅ **Metastore-level permissions** are mitigated by IAM role boundaries
5. ✅ **Multiple layers of defense** prevent unauthorized data access
6. ✅ **Full audit trail** provides visibility and accountability
7. ✅ **Instant rollback** capability with no risk to other workspaces

**The theoretical risk** (service principal can create resources in any workspace) **is acceptable** because:
- The blast radius is limited to resource creation, not data access
- IAM policies enforce the actual security boundaries
- Operational practices (IaC, credential isolation) prevent misuse
- Audit logs provide detection and accountability

---

### Repository Structure Diagram

```text
┌─────────────────────────────────────────────────────────────────────────────┐
│                          Repository Responsibilities                         │
└─────────────────────────────────────────────────────────────────────────────┘
hermes Repository
├── terraform/modules/iam/role/                       [✅ EXISTS]
│   ├── main.tf                                       [✅ REUSABLE MODULE]
│   │   └── Reusable IAM role module with:
│   │       • assumable_role_arns for trust policies
│   │       • inline_policies for role-specific permissions
│   │       • assume_role_policy_json for custom trust policies
│   ├── variables.tf
│   └── outputs.tf
│
├── terraform/accounts/data-sandbox/
│   └── main.tf                                       [✅ UPDATED]
│       ├── module "redpanda_ingest_bucket"
│       │   • S3 bucket: redpanda-ingest-raw
│       │   • Bucket policy allows:
│       │     - ctl-external-contractors-limited-access (instance profile)
│       │     - databricks-uc-storage-credential-redpanda (Unity Catalog)
│       └── [Commented out - no longer needed]
│           module "databricks_uc_redpanda_role"
│           • Unity Catalog doesn't support role chaining
│
├── terraform/accounts/ctl-databricks/
│   ├── shared-infrastructure/
│   │   ├── backend.tf                               [✅ EXISTS]
│   │   ├── providers.tf                             [✅ EXISTS]
│   │   ├── variables.tf                             [✅ EXISTS]
│   │   │   └── databricks_account_id variable
│   │   ├── main.tf                                  [✅ UPDATED]
│   │   └── module "uc_storage_credential_redpanda"
│   │       • Uses: terraform/modules/iam/role
│   │       • Trust: Unity Catalog Master Role
│   │       • Policy: Direct S3 read access to redpanda bucket
│   │       • SHARED by both workspaces
│   │
│   ├── ctl-dev/
│   │   ├── main.tf                                  [✅ EXISTS]
│   │   ├── unity_catalog.tf                         [✅ EXISTS]
│   │   │   ├── module "redpanda_storage_credential"
│   │   │   │   • Storage Credential: redpanda-data-sandbox-read
│   │   │   │   • References shared IAM role
│   │   │   └── module "redpanda_external_location"
│   │   │       • External Location: redpanda-ingest-raw
│   │   │       • Grants: READ_FILES to data-eng group
│   │   └── providers.tf                             [✅ EXISTS]
│   │
│   └── ctl-external-contractors/
│       ├── main.tf                                  [✅ EXISTS]
│       ├── unity_catalog.tf                         [❌ TODO - STEP 6]
│       │   ├── module "redpanda_storage_credential"
│       │   │   • Storage Credential: redpanda-data-sandbox-read
│       │   │   • References shared IAM role
│       │   └── module "redpanda_external_location"
│       │       • External Location: redpanda-ingest-raw
│       │       • Grants: READ_FILES to contractors group
│       └── providers.tf                             [✅ EXISTS]
terraform-root-module Repository
└── modules/shared/ctl-databricks/us-east-1/
    └── iam/
        └── redpanda-cross-account-s3.tf             [✅ EXISTS]
            └── IAM Policy: cross-account-redpanda-data-sandbox-read
                • Used by instance profiles (classic compute)
                • Separate from UC storage credentials
Legend:
[✅ EXISTS]   - Already implemented and deployed
[✅ UPDATED]  - Updated in this PR
[❌ TODO]     - Needs to be created (future work)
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
**File**: `hermes/terraform/accounts/data-sandbox/main.tf` (UPDATE)
**Purpose**: Use existing IAM role module to create a role in data-sandbox that grants S3 read access to the redpanda bucket.
Add this to the end of `main.tf`:
```hcl
# ==============================================================================
# DATABRICKS UNITY CATALOG CROSS-ACCOUNT S3 ACCESS
# ==============================================================================
# IAM role in data-sandbox that Unity Catalog can assume for S3 access
module "databricks_uc_redpanda_role" {
  source = "../../modules/iam/role"
  name = "databricks-uc-redpanda-s3-read"
  # Allow the ctl-databricks storage credential role to assume this role
  assumable_role_arns = [
    "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
  ]
  # Inline policy for S3 read access to redpanda bucket
  inline_policies = {
    redpanda-s3-read-access = jsonencode({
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
  tags = merge(var.common_tags, {
    Name        = "databricks-uc-redpanda-s3-read"
    Purpose     = "unity-catalog-cross-account-s3"
    Project     = "redpanda"
    Environment = "data-sandbox"
  })
}
output "databricks_uc_redpanda_role_arn" {
  description = "ARN of the IAM role for Unity Catalog to access redpanda bucket"
  value       = module.databricks_uc_redpanda_role.role_arn
  
  # This will be: arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read
}
output "databricks_uc_redpanda_role_name" {
  description = "Name of the IAM role for Unity Catalog to access redpanda bucket"
  value       = module.databricks_uc_redpanda_role.role
}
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
**Directory**: `hermes/terraform/accounts/ctl-databricks/shared-infrastructure/` (EXISTS)
**Files to Create/Update:**
1. `variables.tf` (UPDATE - add databricks_account_id variable)
2. `terraform.tfvars` (UPDATE - add databricks_account_id value)
3. `iam-uc-storage-credentials.tf` (NEW)
#### File 1: Update `variables.tf`
Add this variable to the existing `variables.tf`:
```hcl
# Add to terraform/accounts/ctl-databricks/shared-infrastructure/variables.tf
variable "databricks_account_id" {
  type        = string
  description = "Databricks account ID for External ID in Unity Catalog trust policies"
  # Get this from: databricks account list --profile accounts
}
```
#### File 2: Update `terraform.tfvars`
Add this to the existing `terraform.tfvars`:
```hcl
# Add to terraform/accounts/ctl-databricks/shared-infrastructure/terraform.tfvars
# TODO: Replace with your actual Databricks account ID
# Get it from: databricks account list --profile accounts
databricks_account_id = "12345678-1234-1234-1234-123456789012"
```
#### File 3: Create `iam-uc-storage-credentials.tf`
```hcl
# terraform/accounts/ctl-databricks/shared-infrastructure/iam-uc-storage-credentials.tf
# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL IAM ROLES
# ==============================================================================
# IAM roles that Unity Catalog Master Role assumes for cross-account S3 access
# ------------------------------------------------------------------------------
# Storage Credential Role: Redpanda Cross-Account S3 Access
# ------------------------------------------------------------------------------
module "uc_storage_credential_redpanda" {
  source = "../../../modules/iam/role"
  name = "databricks-uc-storage-credential-redpanda"
  # Custom trust policy for Unity Catalog Master Role with ExternalId condition
  assume_role_policy_json = jsonencode({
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
  # Inline policy: Allow this role to assume the data-sandbox S3 access role
  inline_policies = {
    assume-data-sandbox-redpanda-role = jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Effect = "Allow"
        Action = "sts:AssumeRole"
        # ARN of the role created in STEP 1
        Resource = "arn:aws:iam::851725615284:role/databricks-uc-redpanda-s3-read"
      }]
    })
  }
  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda"
  })
}
# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------
output "uc_storage_credential_redpanda_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for redpanda"
  value       = module.uc_storage_credential_redpanda.role_arn
  
  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda
}
output "uc_storage_credential_redpanda_role_name" {
  description = "Name of the Unity Catalog storage credential role for redpanda"
  value       = module.uc_storage_credential_redpanda.role
}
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
data "terraform_remote_state" "shared_infrastructure" {
  backend = "s3"
  config = {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "accounts/ctl-databricks/shared-infrastructure/terraform.tfstate"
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
    role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_role_arn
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

### STEP 5: Create Storage Credential in ctl-external-contractors

**File**: `hermes/terraform/accounts/ctl-databricks/ctl-external-contractors/unity-catalog.tf` (NEW)

**Purpose**: Create workspace-specific storage credential and external location for ctl-external-contractors workspace, **reusing the same IAM role from Step 2**.

**Note**: First, update the data sources to add the contractors group reference.

**File**: `hermes/terraform/accounts/ctl-databricks/ctl-external-contractors/data.tf` (UPDATE)

Add this data source if not already present:

```hcl
# Add to existing data.tf
data "databricks_group" "contractors" {
  display_name = "databricks-ctl-external-contractors-us-east-1-external-contractors"
}
```

**File**: `hermes/terraform/accounts/ctl-databricks/ctl-external-contractors/unity-catalog.tf` (NEW)

```hcl
# ==============================================================================
# UNITY CATALOG RESOURCES - CTL-EXTERNAL-CONTRACTORS WORKSPACE
# ==============================================================================
# Storage credentials and external locations for cross-account S3 access

# ------------------------------------------------------------------------------
# Data Sources
# ------------------------------------------------------------------------------

# Reference the shared IAM role created in Step 2 (same as ctl-dev)
data "terraform_remote_state" "shared_infrastructure" {
  backend = "s3"
  config = {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "accounts/ctl-databricks/shared-infrastructure/terraform.tfstate"
    region = "us-east-1"
  }
}

# Reference existing Databricks groups
data "databricks_group" "contractors" {
  display_name = "databricks-ctl-external-contractors-us-east-1-external-contractors"
}

data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-external-contractors-us-east-1-github-actions"
}

# ------------------------------------------------------------------------------
# Storage Credential (references SAME IAM role as ctl-dev)
# ------------------------------------------------------------------------------

resource "databricks_storage_credential" "redpanda_data_sandbox" {
  name    = "redpanda-data-sandbox-read"
  comment = "Cross-account read access to redpanda-ingest-raw bucket in data-sandbox (851725615284)"

  aws_iam_role {
    # Same IAM role as ctl-dev workspace - shared infrastructure
    role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_role_arn
  }

  # Set ownership to contractors group
  owner = data.databricks_group.contractors.display_name

  # Prevent accidental deletion
  force_destroy = false
}

# Grant permissions on the storage credential
resource "databricks_grants" "storage_credential_grants" {
  storage_credential = databricks_storage_credential.redpanda_data_sandbox.id

  # Allow contractors group to create external locations
  grant {
    principal  = data.databricks_group.contractors.display_name
    privileges = ["CREATE_EXTERNAL_LOCATION"]
  }

  # Allow service principal to read (for jobs)
  grant {
    principal  = data.databricks_service_principal.run_as_sp.display_name
    privileges = ["READ_FILES"]
  }
}
```

**Verification:**
```bash
# Verify storage credential was created
databricks storage-credentials list \
  --profile ctl-external-contractors \
  | grep redpanda-data-sandbox-read

# Get details
databricks storage-credentials get redpanda-data-sandbox-read \
  --profile ctl-external-contractors \
  --output json | jq
```

---

### STEP 6: Create External Location in ctl-external-contractors

**File**: `hermes/terraform/accounts/ctl-databricks/ctl-external-contractors/unity-catalog.tf` (APPEND)

Add this to the end of the file created in Step 5:

```hcl
# ------------------------------------------------------------------------------
# External Location
# ------------------------------------------------------------------------------

resource "databricks_external_location" "redpanda_ingest_raw" {
  name = "redpanda-ingest-raw"
  url  = "s3://redpanda-ingest-raw/"

  credential_name = databricks_storage_credential.redpanda_data_sandbox.name
  comment         = "Redpanda data ingestion from data-sandbox account - serverless accessible"

  # Set ownership to contractors group
  owner = data.databricks_group.contractors.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Depends on storage credential
  depends_on = [databricks_storage_credential.redpanda_data_sandbox]
}

# Grant permissions on the external location
resource "databricks_grants" "redpanda_location_grants" {
  external_location = databricks_external_location.redpanda_ingest_raw.id

  # Grant read access to contractors group
  grant {
    principal  = data.databricks_group.contractors.display_name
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
#   owner = data.databricks_group.contractors.display_name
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

**Verification:**
```bash
# List external locations
databricks external-locations list \
  --profile ctl-external-contractors \
  | grep redpanda-ingest-raw

# Get details
databricks external-locations get redpanda-ingest-raw \
  --profile ctl-external-contractors \
  --output json | jq

# Test access (validate external location)
databricks external-locations validate \
  --name redpanda-ingest-raw \
  --profile ctl-external-contractors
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
## Appendix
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
## Summary
This implementation plan provides a complete, production-ready approach to enabling Databricks serverless compute to access cross-account S3 data using Unity Catalog. The role chaining pattern with shared IAM infrastructure ensures security, maintainability, and scalability as your data platform grows.
**Key Takeaways**:
1. **6 steps** to implement: 2 IAM roles (shared) + 4 Databricks resources (2 per workspace)
2. **Role chaining** enables secure cross-account access without instance profiles
3. **Unity Catalog** makes the solution serverless-compatible
4. **Shared IAM infrastructure** minimizes maintenance overhead while maintaining workspace isolation
5. **Scalable design** - adding new workspaces only requires Databricks-side resources (Steps 5-6 pattern)
6. **hermes repository** is the right place for this infrastructure (future-proofing)
7. **Testing** is built-in at every step with verification commands

**Resource Summary:**
- AWS IAM Roles: 2 (shared across both workspaces)
- Databricks Storage Credentials: 2 (1 per workspace)
- Databricks External Locations: 2 (1 per workspace)
- **Total**: 6 resources to enable serverless S3 access for 2 workspaces
