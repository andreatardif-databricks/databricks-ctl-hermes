# 0006: Cross-Account Databricks Instance Profiles for ctl-stage

* Status: *proposed*
* Date Created: 2026-01-26
* Deciders: Akbar Pasha, [TBD - need reviewers]
* Informed: Data Engineering, DevOps

## Context and Problem Statement

The ctl-stage Databricks workspace is deployed in **us-staging** (092841053073), but the Databricks account-level resources (cross-account roles, instance profiles) are managed in **ctl-databricks** (135624721198). This creates a cross-account IAM challenge that doesn't exist for ctl-dev and ctl-prod, which are entirely within ctl-databricks.

The `user-base` Terraform module attempts to:
1. Create an instance profile role in the account where it runs (ctl-databricks)
2. Attach the `workspace_library_bucket_access_policy` from us-staging to this role

AWS IAM does not allow attaching a policy from one account to a role in another account, causing the deployment to fail:

```
NoSuchEntity: Policy arn:aws:iam::092841053073:policy/ctl-stage-library-bucket-access
does not exist or is not attachable
```

**Why this matters:** Instance profiles give Databricks clusters IAM permissions to access S3 buckets, Secrets Manager, and other AWS resources. Without instance profiles, ctl-stage clusters cannot access data or secrets.

**Related tickets:**
- [DATA-1710](https://crisistextline.atlassian.net/browse/DATA-1710) - Fix ctl-stage user-base cross-account IAM architecture
- [DATA-1429](https://crisistextline.atlassian.net/browse/DATA-1429) - STAGE: Set up ctl-stage workspace with synthetic data

## Decision Drivers

* Instance profiles must have IAM permissions to access the workspace's S3 library bucket
* The Databricks cross-account workspace role (in ctl-databricks) must be able to PassRole the instance profile
* Solution should be maintainable and not create policy drift
* Should work within AWS IAM constraints (no cross-account policy attachments)
* Ideally should not require changes to other workspaces (ctl-dev, ctl-prod)

## Considered Options

1. **Redesign instance-profile module for cross-account scenarios**
2. **Create duplicate library bucket policy in ctl-databricks**
3. **Use cross-account assume-role pattern for instance profiles**
4. **Move ctl-stage workspace entirely to ctl-databricks account**
5. **Skip instance profiles for ctl-stage**

## Decision Outcome

Chosen option: **Option 1 - Redesign instance-profile module**, because it provides a clean architectural solution that works within AWS constraints and can be reused for future cross-account workspaces.

### Implementation Approach

Split the instance-profile resources across accounts:

**In us-staging (where workspace lives):**
- Instance profile IAM role (`ctl-stage-base`)
- Policy attachments (library bucket access, secrets, etc.)
- Trust policy allowing EC2 to assume the role

**In ctl-databricks (where Databricks cross-account role lives):**
- Create PassRole policy referencing the us-staging instance profile role ARN
- Attach PassRole policy to the Databricks cross-account workspace role
- This allows Databricks to launch clusters with the us-staging instance profile

Note: IAM policies CAN reference ARNs from other accounts - the restriction is only that you can't attach a policy from account A to a role in account B. Creating a policy in ctl-databricks that references a us-staging ARN works fine.

```
ctl-databricks (135624721198)              us-staging (092841053073)
┌─────────────────────────────┐           ┌─────────────────────────────┐
│ Databricks cross-account    │           │ Instance profile role       │
│ workspace role              │──────────>│ (ctl-stage-base)            │
│                             │  PassRole │                             │
│ + PassRole policy for       │           │ + library bucket policy     │
│   us-staging role ARN       │           │ + secrets policy            │
└─────────────────────────────┘           └─────────────────────────────┘
```

### Required Changes

1. **terraform-root-modules:** Modify `terraform/common/databricks/instance-profile/` to accept an optional `cross_account_passrole_target` variable
2. **terraform-root-modules:** Update `terraform/logicalgroups/data-pipeline/databricks/user-base/` to pass cross-account configuration
3. **Spacelift:** The ctl-stage user-base stack needs `aws_integration_key: us_staging` (already done in PR #1663)

## Consequences

**Good:**
- Clean separation of concerns - each resource lives in the appropriate account
- Reusable pattern for future cross-account workspaces
- No policy duplication or drift
- Works within AWS IAM constraints

**Bad:**
- Requires module refactoring
- Adds complexity to the instance-profile module
- Two Terraform applies needed (one per account) for initial setup

**Neutral:**
- No impact on existing ctl-dev/ctl-prod workspaces (they use single-account pattern)

## Backward Compatibility

**This change will NOT affect ctl-dev or ctl-prod.**

The proposed module changes are purely additive:

1. **New optional variable**: The `cross_account_passrole_target` variable will have a default of `null`
2. **Conditional logic**: When the variable is not set, the module behaves exactly as it does today
3. **No changes to existing calls**: ctl-dev and ctl-prod user-base stacks don't need any modifications

The module changes use conditional resource creation:

```hcl
# Only created when cross_account_passrole_target is provided
resource "aws_iam_role_policy_attachment" "cross_account_passrole" {
  count = var.cross_account_passrole_target != null ? 1 : 0
  # ...
}
```

**Verification approach:**
- After merging, run `terraform plan` on ctl-dev and ctl-prod user-base stacks
- Expected result: "No changes" (or unrelated pending changes)
- If any instance-profile resources show changes, that's a bug in the implementation

## Pros and Cons of the Options

### Option 1: Redesign instance-profile module (Recommended)

* Good, because it creates a reusable pattern for cross-account workspaces
* Good, because resources live in the correct accounts (follows least privilege)
* Good, because no policy duplication
* Bad, because requires module refactoring
* Bad, because initial setup requires coordination between accounts

### Option 2: Duplicate library bucket policy in ctl-databricks

* Good, because quick to implement
* Bad, because creates policy drift (two policies to maintain)
* Bad, because the policy in ctl-databricks can't reference us-staging bucket ARN without cross-account setup anyway

### Option 3: Cross-account assume-role pattern

* Good, because very flexible
* Bad, because significantly more complex
* Bad, because changes how clusters authenticate to AWS
* Bad, because requires application-level changes

### Option 4: Move ctl-stage to ctl-databricks

* Good, because consistent with ctl-dev/ctl-prod architecture
* Bad, because workspace already deployed in us-staging
* Bad, because may require workspace recreation
* Bad, because doesn't solve the underlying architectural limitation

### Option 5: Skip instance profiles for ctl-stage

* Good, because unblocks Okta SSO setup immediately
* Bad, because clusters cannot access S3 data or secrets
* Bad, because ctl-stage becomes unusable for real workloads

## More Information

### Current Architecture (ctl-dev/ctl-prod)

All resources in single account (ctl-databricks):
- Workspace
- Instance profile role
- Library bucket
- Policies

### ctl-stage Architecture (Cross-Account)

- Workspace + library bucket: us-staging (092841053073)
- Databricks account resources: ctl-databricks (135624721198)

### Related PRs

- [TRM PR #1663](https://github.com/CrisisTextLine/terraform-root-modules/pull/1663) - Per-stack AWS integration override (merged)
- [devops-cli PR #92](https://github.com/CrisisTextLine/devops-cli/pull/92) - aws_integration_key support (merged)
