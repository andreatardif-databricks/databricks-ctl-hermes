# Redpanda CDC Pipeline Deployment Guide

This guide covers deploying Redpanda BYOC (Bring Your Own Cloud) to a new AWS account and setting up CDC pipelines from PostgreSQL to S3.

## Architecture Overview

```
PostgreSQL Source A  ──┐
PostgreSQL Source B  ──┤  VPC Peering + Security Group
PostgreSQL Source N  ──┘
         │
         ▼
Redpanda BYOC Cluster
redpanda-connect-pipeline role
         │
         ├──► Pipeline A  (assume IAM role A)  ──►  S3 Bucket A
         │
         ├──► Pipeline B  (assume IAM role B)  ──►  S3 Bucket B
         │
         └──► Pipeline N  (assume IAM role N)  ──►  S3 Bucket N
```

**Key points:**
- Redpanda BYOC runs inside your AWS account — Redpanda manages the VPC and cluster infrastructure
- One shared Redpanda cluster serves all pipelines in the environment
- Each pipeline has its own S3 bucket destination, IAM user for S3 access, and IAM role for RDS IAM auth
- All Terraform state is stored in `hermes-{env}-terraform-state` S3 bucket

---

## Prerequisites

Before starting, collect the following values from the target AWS account and the source database team:

| Item | Where to Get |
|---|---|
| Source DB VPC ID (per source) | AWS Console → VPC, or ask source DB team |
| Source DB VPC CIDR (per source) | AWS Console → VPC |
| Source DB security group ID (per source) | AWS Console → RDS → security groups |
| Redpanda Cloud API credentials | Redpanda Cloud Console → Service Accounts |

---

## Deployment Order

> **Important:** Steps must be followed in order. Each step depends on outputs from the previous step.

---

### Step 1 — Create Redpanda API Credentials Secret (bootstrap)

**Terraform path:** `terraform/bootstrap/{env}/secrets.tf`

**Spacelift stack:** `{env}-bootstrap`

**What this creates:**
- AWS Secrets Manager secret: `redpanda/cloud/api-credentials`
- Created with placeholder values — must be manually updated with real credentials

**Steps:**

1. Apply the `{env}-bootstrap` Spacelift stack. This creates the secret with placeholder values:
```json
{
  "REDPANDA_CLIENT_ID": "PLACEHOLDER_UPDATE_IN_AWS_CONSOLE",
  "REDPANDA_CLIENT_SECRET": "PLACEHOLDER_UPDATE_IN_AWS_CONSOLE"
}
```

2. Get the real credentials from the **Redpanda Cloud Console**:
   - Go to `console.redpanda.com` → your organisation → **Service Accounts**
   - Create a new service account with admin permissions
   - Copy the **Client ID** and **Client Secret**

3. Update the secret in AWS Console (or CLI) with the real values:
```bash
aws secretsmanager put-secret-value \
  --secret-id "redpanda/cloud/api-credentials" \
  --secret-string '{"REDPANDA_CLIENT_ID":"rpk_xxx","REDPANDA_CLIENT_SECRET":"your_secret"}'
```

> **Note:** The secret is created with `ignore_secret_changes = true` — Terraform will never overwrite manually updated values on future applies.

---

### Step 2 — Create S3 Buckets (shared-infrastructure)

**Terraform path:** `terraform/accounts/{env}/shared-infrastructure/`

**Spacelift stack:** `{env}-shared-infrastructure`

**What this creates:**
- One S3 bucket per pipeline source, following the naming pattern:
  `hermes-{env}-{region}-{workspace}-redpanda-ingest-raw`

**Steps:**
1. Apply the `{env}-shared-infrastructure` Spacelift stack
2. S3 buckets will be created with AES256 encryption

> Bucket names follow the pattern `{project}-{env}-{region}-{workspace}-redpanda-ingest-raw`.

---

### Step 3 — Create Spacelift Stacks

**Terraform paths:** `terraform/spacelift/{env}/`

**What this creates:**
- Spacelift stack for the Redpanda cluster (`shared-infrastructure/redpanda`)
- One Spacelift stack per pipeline workspace (`{workspace}`)

**Steps:**

Apply each Spacelift stack Terraform config locally:
```bash
# Redpanda cluster stack
cd terraform/spacelift/{env}/shared-infrastructure/redpanda
tofu init && tofu apply

# Per-workspace pipeline stack (repeat for each workspace)
cd terraform/spacelift/{env}/{workspace}
tofu init && tofu apply
```

> Each stack is configured in `spacelift/{env}/{folder}/main.tf` and uses the `modules/spacelift/stack` module. The Redpanda stack uses `duration_seconds = 7200` (2 hours) because BYOC cluster operations take 50+ minutes.

---

### Step 4 — Create Redpanda Cluster (without VPC peering)

**Terraform path:** `terraform/accounts/{env}/shared-infrastructure/redpanda/`

**Spacelift stack:** `{env}-redpanda`

**What this creates:**
- Redpanda resource group
- Redpanda network (BYOC VPC — must not overlap with any source DB VPCs)
- Redpanda BYOC cluster

**Steps:**

1. In `redpanda/variables.tf`, confirm these values for the new environment:
   - `redpanda_cidr_block` — must not overlap with any source DB VPCs
   - `redpanda_cluster_name`
   - `redpanda_throughput_tier`

2. **Comment out `vpc_peering.tf`** before first apply — the Redpanda VPC must exist before it can be peered:
   - The peering module references `data.aws_vpc.redpanda.id` which won't exist until the cluster is deployed

3. Trigger the `{env}-redpanda` Spacelift stack

> Cluster creation takes **30–60 minutes**. The Spacelift stack has a 2-hour timeout set.

4. After apply, note the outputs — especially `redpanda_cluster_id`, which is used in IAM role trust policies in later steps.

---

### Step 5 — Set Up VPC Peering to Source Databases

**Terraform path:** `terraform/accounts/{env}/shared-infrastructure/redpanda/vpc_peering.tf`

**Prerequisites from source DB team (per source):**
- Source DB VPC ID and CIDR
- Source DB RDS security group ID

**What this creates (per source):**
- VPC peering connection: Redpanda VPC ↔ Source DB VPC
- Route table entries on both sides of the peering connection
- **Security group ingress rule** on the source DB security group — allows port `5432/tcp` from the Redpanda CIDR block

**Steps:**

1. Fill in `terraform.tfvars` for each source DB:
```hcl
# Repeat per source
source_vpc_id               = "vpc-xxxxxxxxxxxxxxxxx"
source_vpc_cidr             = "10.x.x.x/xx"
source_db_security_group_id = "sg-xxxxxxxxxxxxxxxxx"
```

2. Uncomment `vpc_peering.tf`

3. Trigger the `{env}-redpanda` Spacelift stack again

> **Note:** If all VPCs are in the same AWS account, `auto_accept = true` can be set — no manual peering acceptance needed. The security group rule for port `5432` is applied automatically to the source DB security group.

---

### Step 6 — Create Pipelines

**Terraform path:** `terraform/accounts/{env}/{workspace}/`

**Spacelift stack:** `{env}-{workspace}`

#### Prerequisite: Source DB User Setup

Before applying, ask the source DB team to create the IAM-authenticated PostgreSQL user:

```sql
CREATE USER redpanda_cdc_iam;
GRANT rds_iam TO redpanda_cdc_iam;
GRANT rds_replication TO redpanda_cdc_iam;

-- Grant SELECT on each table to be monitored
GRANT SELECT ON TABLE <table_name> TO redpanda_cdc_iam;

-- Create replication publication
CREATE PUBLICATION redpanda_pub FOR TABLE <table1>, <table2>;
```

Also confirm with the source DB team:
- The PostgreSQL replication slot name
- The Aurora cluster endpoint hostname

#### Configure `terraform.tfvars`

For each workspace, fill in `terraform.tfvars`:

```hcl
postgres_aws_endpoint   = "<cluster-endpoint>.<region>.rds.amazonaws.com:5432"
postgres_iam_role_arn   = "arn:aws:iam::{account_id}:role/hermes-{env}-{region}-{workspace}-db-redpanda-cdc-iam"
postgres_tables         = ["table_a", "table_b"]
postgres_slot_name      = "redpanda_{workspace}_slot"
redpanda_pipeline_state = "stopped"   # Keep stopped until secrets are added in Step 7
```

#### What this creates:
- **IAM user** (`hermes-{env}-{region}-{workspace}-redpanda-s3-pipeline`) with S3 write access
  - Access key stored in AWS Secrets Manager under `redpanda/iam-users/`
- **IAM policy** scoped to the specific S3 bucket and path prefix
- **IAM role** (`hermes-{env}-{region}-{workspace}-db-redpanda-cdc-iam`) for RDS IAM auth
  - Trust policy allows the Redpanda Connect pipeline role to assume it
  - Inline policy grants `rds-db:connect` to the `redpanda_cdc_iam` DB user
- **Redpanda pipeline** (created in `stopped` state)

**Steps:**

Trigger the `{env}-{workspace}` Spacelift stack for each workspace.

---

### Step 7 — Add Secrets in Redpanda UI (Manual)

After Step 6 applies successfully, manually add the following secrets in the **Redpanda Cloud Console** under your cluster's Secrets section.

#### Find the IAM access keys

The IAM user access keys were stored in AWS Secrets Manager during apply:

```bash
# Access key ID
aws secretsmanager get-secret-value \
  --secret-id "redpanda/iam-users/hermes-{env}-{region}-{workspace}-redpanda-s3-pipeline/access-key-id" \
  --query SecretString --output text

# Secret access key
aws secretsmanager get-secret-value \
  --secret-id "redpanda/iam-users/hermes-{env}-{region}-{workspace}-redpanda-s3-pipeline/secret-access-key" \
  --query SecretString --output text
```

#### Secrets to add in Redpanda UI (per workspace)

| Secret Name | Value | Notes |
|---|---|---|
| `POSTGRES_DSN_{WORKSPACE}` | `postgres://redpanda_cdc_iam@<cluster-endpoint>...` | DSN without password (IAM auth) |
| `AWS_ACCESS_KEY_ID_{WORKSPACE}` | From AWS SM above | IAM user for S3 access |
| `AWS_SECRET_ACCESS_KEY_{WORKSPACE}` | From AWS SM above | IAM user for S3 access |

> **Note:** Redpanda BYOC secrets are stored in Redpanda's own namespace within AWS Secrets Manager. They cannot reference arbitrary AWS SM paths directly — they must be copied into Redpanda via the UI or API and referenced in pipelines using `${secrets.SECRET_NAME}` syntax.

---

### Step 8 — Start the Pipelines

Once all secrets are added, update `terraform.tfvars` to start the pipelines:

```hcl
redpanda_pipeline_state = "running"
```

Trigger the Spacelift stacks again to apply. The pipelines will start and begin streaming CDC events from the source PostgreSQL to S3.

#### Verify the pipelines are working

In the Redpanda Cloud Console:
1. Navigate to your cluster → Pipelines
2. Confirm the pipeline status is `running`
3. Check pipeline logs for any connection errors
4. Verify S3 objects are being created in the target buckets

```bash
# Check S3 for incoming data
aws s3 ls s3://hermes-{env}-{region}-{workspace}-redpanda-ingest-raw/ --recursive | head -20
```

---

## Troubleshooting

### `sts:AssumeRole` 403 on the RDS IAM role

The Redpanda Connect pipeline role is not in the trust policy. Verify:
- The `redpanda_cluster_id` output from Step 4 matches the cluster ID in the trust policy ARN
- The IAM role was created **after** the cluster (so `local.redpanda_cluster_id` resolves correctly)

### Pipeline cannot connect to PostgreSQL

Check in order:
1. VPC peering is active and route tables are updated (Step 5)
2. Security group allows port `5432` from the Redpanda CIDR block (Step 5)
3. `redpanda_cdc_iam` user exists in PostgreSQL and has `rds_iam` grant (Step 6 prerequisite)
4. `POSTGRES_DSN_{WORKSPACE}` secret is set in Redpanda UI (Step 7)

### Pipeline cannot write to S3

1. Confirm `AWS_ACCESS_KEY_ID_{WORKSPACE}` and `AWS_SECRET_ACCESS_KEY_{WORKSPACE}` are set in Redpanda UI (Step 7)
2. Confirm the IAM user policy allows `s3:PutObject` on the correct bucket and path prefix

---

## Terraform State Paths

| Stack | State Key |
|---|---|
| shared-infrastructure | `accounts/{env}/shared-infrastructure/terraform.tfstate` |
| shared-infrastructure/redpanda | `accounts/{env}/redpanda/terraform.tfstate` |
| {workspace} | `accounts/{env}/{workspace}/terraform.tfstate` |
| spacelift/shared-infrastructure | `spacelift/{env}/shared-infrastructure/terraform.tfstate` |
| spacelift/redpanda | `spacelift/{env}/redpanda/terraform.tfstate` |
| spacelift/{workspace} | `spacelift/{env}/{workspace}/terraform.tfstate` |

All state is stored in `hermes-{env}-terraform-state` S3 bucket with `use_lockfile = true` (OpenTofu 1.8+ native locking).
