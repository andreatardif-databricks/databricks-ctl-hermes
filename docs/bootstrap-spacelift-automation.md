# Bootstrap Spacelift Automation

This document describes how to automate bootstrap management via Spacelift, eliminating local state files and enabling PR-based workflows for infrastructure changes.

## Current State

Currently, bootstrap terraform is run locally with state stored locally:

```
terraform/bootstrap/{account}/
  └─ State: Local (terraform.tfstate in directory)
  └─ Run: Manually via `tofu apply`
  └─ Problem: State not shared, not backed up, manual process
```

## Proposed Architecture

Move bootstrap state to a shared S3 bucket and manage via Spacelift stacks.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         Proposed Architecture                                │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  MANUAL (one-time, ever):                                                   │
│    S3 bucket: hermes-bootstrap-state (in ctl-databricks account)            │
│                                                                              │
│  SPACELIFT MANAGED (from then on):                                          │
│    terraform/bootstrap/ctl-databricks/  → Spacelift stack                   │
│    terraform/bootstrap/us-staging/      → Spacelift stack                   │
│    terraform/bootstrap/data-sandbox/    → Spacelift stack                   │
│                                                                              │
│  State paths:                                                               │
│    s3://hermes-bootstrap-state/ctl-databricks/terraform.tfstate             │
│    s3://hermes-bootstrap-state/us-staging/terraform.tfstate                 │
│    s3://hermes-bootstrap-state/data-sandbox/terraform.tfstate               │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## What Bootstrap Creates

Each bootstrap creates the prerequisites for Spacelift to manage an AWS account:

| Resource | Example Name | Purpose |
|----------|--------------|---------|
| **S3 Bucket** | `hermes-ctl-databricks-terraform-state` | Terraform state for account stacks |
| **Spacelift IAM Role** | `hermes-ctl-databricks-spacelift-deploy` | IAM role Spacelift assumes to deploy |
| **GitHub OIDC** (optional) | `hermes-us-east-1-github-actions` | CI/CD access to Secrets Manager |
| **KMS Key** (optional) | - | State encryption |

### The Spacelift Deploy Role

The Spacelift deploy role is the key resource:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                     The Spacelift Deploy Role                                │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  Role: hermes-{account}-spacelift-deploy                                    │
│                                                                              │
│  WHO can assume it:                                                         │
│    └─ Spacelift (AWS account 324880187172)                                  │
│    └─ Condition: ExternalId matches "CrisisTextLine@*"                      │
│                                                                              │
│  WHAT it can do:                                                            │
│    └─ Create/modify S3, EC2, IAM roles, Secrets, KMS, etc.                  │
│    └─ Basically "deploy anything" in that AWS account                       │
│                                                                              │
│  USED BY:                                                                   │
│    └─ ALL Spacelift stacks that deploy to that account                      │
│    └─ Including the bootstrap stack itself (after first run)                │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## How It All Fits Together

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          How It All Fits Together                            │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  BOOTSTRAP creates:                  SPACELIFT STACKS use:                  │
│                                                                              │
│  ┌─────────────────────────┐         ┌─────────────────────────────────┐    │
│  │ S3 Bucket               │ ◄────── │ State storage for account TF    │    │
│  │ (terraform state)       │         │                                 │    │
│  └─────────────────────────┘         │                                 │    │
│                                      │                                 │    │
│  ┌─────────────────────────┐         │ IAM role to assume when         │    │
│  │ Spacelift Deploy Role   │ ◄────── │ running terraform apply         │    │
│  │ (IAM role)              │         │                                 │    │
│  └─────────────────────────┘         └─────────────────────────────────┘    │
│                                                                              │
│  Bootstrap creates the PREREQUISITES for Spacelift to manage the account.   │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Dependency Chain

There are no circular dependencies:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                            Dependency Chain                                  │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  hermes-bootstrap-state (S3 bucket) [MANUAL - one time]                     │
│       │                                                                      │
│       │ stores state for                                                    │
│       ▼                                                                      │
│  Spacelift Stack: "hermes-bootstrap-ctl-databricks"                         │
│       │                                                                      │
│       │ runs terraform/bootstrap/ctl-databricks/ which creates              │
│       ▼                                                                      │
│  hermes-ctl-databricks-terraform-state (S3 bucket)                          │
│  hermes-ctl-databricks-spacelift-deploy (IAM role)                          │
│       │                                                                      │
│       │ used by                                                             │
│       ▼                                                                      │
│  Spacelift Stack: "hermes-ctl-databricks-ctl-dev"                           │
│       │                                                                      │
│       │ runs terraform/accounts/ctl-databricks/ctl-dev/                     │
│       ▼                                                                      │
│  Actual infrastructure (Databricks workspace, Unity Catalog, etc.)          │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Key insight:** Bootstrap stack and account stacks use the SAME IAM role. The bootstrap stack creates the role it itself uses (after the first run).

---

## Spacelift UI View

All stacks appear as flat, equal peers in the Spacelift UI:

```
┌──────────────────────────────────────────────────────────────────┐
│ Stacks                                                            │
├──────────────────────────────────────────────────────────────────┤
│ ○ hermes-bootstrap-ctl-databricks                                │
│ ○ hermes-bootstrap-us-staging                                    │
│ ○ hermes-bootstrap-data-sandbox                                  │
│ ○ hermes-ctl-databricks-ctl-dev                                  │
│ ○ hermes-ctl-databricks-ctl-prod                                 │
│ ○ hermes-ctl-databricks-shared-infrastructure                    │
│ ○ hermes-us-staging-ctl-stage                                    │
│ ○ hermes-data-sandbox                                            │
└──────────────────────────────────────────────────────────────────┘

There is NO visual parent-child hierarchy.
They're all independent stacks - just some CREATE resources others USE.
```

---

## Implementation Plan

### Phase 1: Create Shared Bootstrap State Bucket

**One-time manual setup:**

```bash
# Create the bootstrap state bucket in ctl-databricks account
aws s3 mb s3://hermes-bootstrap-state --region us-east-1

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket hermes-bootstrap-state \
  --versioning-configuration Status=Enabled

# Block public access
aws s3api put-public-access-block \
  --bucket hermes-bootstrap-state \
  --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# Enable encryption
aws s3api put-bucket-encryption \
  --bucket hermes-bootstrap-state \
  --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
```

### Phase 2: Add Backend Configuration to Bootstraps

Add `backend.tf` to each bootstrap directory:

**terraform/bootstrap/ctl-databricks/backend.tf:**
```hcl
terraform {
  backend "s3" {
    bucket       = "hermes-bootstrap-state"
    key          = "ctl-databricks/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

**terraform/bootstrap/us-staging/backend.tf:**
```hcl
terraform {
  backend "s3" {
    bucket       = "hermes-bootstrap-state"
    key          = "us-staging/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

**terraform/bootstrap/data-sandbox/backend.tf:**
```hcl
terraform {
  backend "s3" {
    bucket       = "hermes-bootstrap-state"
    key          = "data-sandbox/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

### Phase 3: Migrate Existing State

For existing bootstraps with local state:

```bash
cd terraform/bootstrap/ctl-databricks

# Reinitialize with new backend (will prompt to migrate)
tofu init -migrate-state

# Verify state was migrated
tofu state list
```

### Phase 4: Create Spacelift Stacks for Bootstraps

Create Spacelift stacks via UI or terraform:

| Stack Name | Project Root | IAM Role |
|------------|--------------|----------|
| `hermes-bootstrap-ctl-databricks` | `terraform/bootstrap/ctl-databricks` | `hermes-ctl-databricks-spacelift-deploy` |
| `hermes-bootstrap-us-staging` | `terraform/bootstrap/us-staging` | `hermes-us-staging-spacelift-deploy` |
| `hermes-bootstrap-data-sandbox` | `terraform/bootstrap/data-sandbox` | `hermes-data-sandbox-spacelift-deploy` |

**Stack configuration:**
- Repository: `hermes`
- Branch: `main`
- Terraform workflow tool: `OPEN_TOFU`
- Autodeploy: `false` (require manual approval for bootstrap changes)

---

## Handling New Accounts

For a new AWS account (e.g., `us-prod`):

### Step 1: Create Bootstrap Terraform

```bash
# Copy from existing bootstrap
cp -r terraform/bootstrap/us-staging terraform/bootstrap/us-prod

# Update variables.tf defaults
# Update backend.tf key path
```

### Step 2: First Run (Local)

The IAM role doesn't exist yet, so first run must be local:

```bash
cd terraform/bootstrap/us-prod

# Initialize (state goes to hermes-bootstrap-state bucket)
tofu init

# Apply (creates IAM role and S3 bucket)
tofu apply
```

### Step 3: Create Spacelift Stack

Now that the IAM role exists, create the Spacelift stack:
- Uses the role that was just created
- From now on, Spacelift manages the bootstrap

### Step 4: Spacelift Manages It

Any future changes to `terraform/bootstrap/us-prod/` trigger Spacelift runs.

---

## Benefits

| Aspect | Before | After |
|--------|--------|-------|
| State storage | Local files | Shared S3 bucket |
| State backup | Manual | Automatic (S3 versioning) |
| Collaboration | Difficult (state conflicts) | Easy (remote state) |
| Audit trail | None | Spacelift run history |
| Change workflow | Manual `tofu apply` | PR-based with approval |
| Consistency | Varies by operator | Standardized via Spacelift |

---

## Folder Structure (After Implementation)

```
terraform/
├── bootstrap/
│   ├── ctl-databricks/
│   │   ├── backend.tf          # NEW - points to hermes-bootstrap-state
│   │   ├── s3.tf
│   │   ├── spacelift.tf
│   │   ├── github-oidc.tf
│   │   ├── kms.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   ├── locals.tf
│   │   └── versions.tf
│   │
│   ├── us-staging/
│   │   ├── backend.tf          # NEW
│   │   └── ... (same structure)
│   │
│   └── data-sandbox/
│       ├── backend.tf          # NEW
│       └── ... (same structure)
│
├── spacelift/                   # Existing - stack definitions
│   └── ...
│
├── accounts/                    # Existing - actual infrastructure
│   └── ...
│
└── modules/                     # Existing - shared modules
    └── ...
```

---

## Checklist

- [ ] Create `hermes-bootstrap-state` S3 bucket manually
- [ ] Add `backend.tf` to `terraform/bootstrap/ctl-databricks/`
- [ ] Add `backend.tf` to `terraform/bootstrap/data-sandbox/`
- [ ] Add `backend.tf` to `terraform/bootstrap/us-staging/`
- [ ] Migrate existing local state to S3 for ctl-databricks
- [ ] Migrate existing local state to S3 for data-sandbox
- [ ] Create Spacelift stack for `hermes-bootstrap-ctl-databricks`
- [ ] Create Spacelift stack for `hermes-bootstrap-data-sandbox`
- [ ] Create Spacelift stack for `hermes-bootstrap-us-staging`
- [ ] Test PR workflow triggers Spacelift plan
- [ ] Document in team runbook

---

## References

- [Spacelift AWS Integration](https://docs.spacelift.io/integrations/cloud-providers/aws)
- [Terraform S3 Backend](https://opentofu.org/docs/language/settings/backends/s3/)
- [Hermes Bootstrap README](../terraform/bootstrap/ctl-databricks/README.md)
