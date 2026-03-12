# Bootstrapping a New AWS Account in Hermes

This guide walks through the full process of bootstrapping a new AWS account for Hermes infrastructure management. The bootstrap creates foundational resources (IAM roles, S3 bucket, OIDC trust) so that GitHub Actions CI and Spacelift can operate in the account.

## What Gets Created

| Resource | Name Pattern | Purpose |
|----------|-------------|---------|
| GitHub OIDC provider | `token.actions.githubusercontent.com` | Federated auth for GHA workflows (may already exist) |
| GitHub Actions IAM role | `hermes-<region>-github-actions` | CI runs `tofu plan/apply` for the bootstrap itself |
| Spacelift deploy role | `hermes-<env>-spacelift-deploy` | Spacelift deploys actual infrastructure into the account |
| S3 bucket | `hermes-<env>-terraform-state` | State storage for Spacelift-managed stacks in this account |

### How the two IAM roles differ

```
GitHub Actions (CI)  --OIDC-->  hermes-<region>-github-actions
                                (bootstrap management only, scoped permissions)

Spacelift            --AssumeRole + ExternalID-->  hermes-<env>-spacelift-deploy
                                                   (broad infra deployment permissions)
```

- The **GHA role** uses OIDC federation (no long-lived credentials). Its trust policy restricts access to `repo:CrisisTextLine/hermes:*`.
- The **Spacelift role** uses a traditional cross-account trust with Spacelift's AWS account (`324880187172`) and an external ID condition.

## Prerequisites

- AWS SSO access to both **shared-infra** and the **target account**
- OpenTofu installed (`brew install opentofu`)
- `gh` CLI authenticated

## The Chicken-and-Egg Problem

CI needs the GHA IAM role to authenticate, but the bootstrap PR is what creates that role. So the very first apply **must be done manually** from your local machine. After that, all future changes go through PRs and CI automatically.

## Step-by-Step Process

This is designed to be done across multiple small PRs for clean review and safe rollout.

---

### PR 1: Bootstrap Terraform Config

Create the Terraform config for the new account. Copy from an existing bootstrap (e.g., `preprod`) and adjust:

```bash
cp -r terraform/bootstrap/preprod terraform/bootstrap/<new-account>
```

Update these files:

- **`versions.tf`** - Change the state key to `bootstrap/<new-account>/terraform.tfstate`
- **`terraform.tfvars`** - Update `environment`, `aws_region`, and importantly:
  - Set `create_oidc_provider = false` if the GitHub OIDC provider already exists in the account (check with `aws iam list-open-id-connect-providers --profile <account>`)
  - Set `create_oidc_provider = true` only if no OIDC provider exists yet
- **`spacelift.tf`** - Review permissions for the Spacelift deploy role

Add the new account to the bootstrap workflow (`.github/workflows/bootstrap.yml`):
- Add to `workflow_dispatch` options list
- Add to `BOOTSTRAP_CONFIG` JSON map with `account_id`, `region`, and `role_arn`

> **Note:** CI checks on this PR will fail for the new account -- that's expected. The GHA role doesn't exist yet. Other accounts' checks should still pass.

---

### Manual Step: Local Bootstrap (between PR 1 and PR 2)

After PR 1 is reviewed but before or after merge, apply the bootstrap locally in two parts.

#### Part A: Create the GHA role in the target account

```bash
cd terraform/bootstrap/<new-account>

# Init (shared-infra creds for S3 state backend)
AWS_PROFILE=shared-infra tofu init

# Apply only the OIDC module (GHA role + policy)
AWS_PROFILE=shared-infra tofu plan -var aws_profile=<account-profile> -target=module.github_oidc
AWS_PROFILE=shared-infra tofu apply -var aws_profile=<account-profile> -target=module.github_oidc
```

This creates:
- The GHA IAM role (e.g., `hermes-us-east-1-github-actions`)
- Its inline policy (state bucket access, IAM management, etc.)
- The OIDC provider (only if `create_oidc_provider = true`)

#### Part B: Update the shared-infra bucket policy

The shared-infra S3 bucket policy needs to allow the new account's GHA role to read/write state. This change should be in your PR (in `terraform/bootstrap/shared-infra/s3.tf`), adding the new account to `cross_account_bootstrap_access`.

**Important ordering:** Apply this *after* Part A. S3 bucket policies validate that IAM principals actually exist -- if the GHA role doesn't exist yet, the bucket policy apply will fail with `MalformedPolicy: Invalid principal`.

```bash
cd terraform/bootstrap/shared-infra
AWS_PROFILE=shared-infra tofu init
AWS_PROFILE=shared-infra tofu plan -var aws_profile=shared-infra
AWS_PROFILE=shared-infra tofu apply -var aws_profile=shared-infra
```

#### Part C: Create the GitHub Environment

Create a GitHub Environment for the new account so deployment workflows can use it:

```bash
# Create environment with data-eng team as required reviewers
gh api repos/CrisisTextLine/hermes/environments/<new-account> \
  -X PUT --input - <<'EOF'
{
  "reviewers": [
    {"type": "Team", "id": 10914592}
  ],
  "deployment_branch_policy": null
}
EOF

# Add the GHA role ARN as an environment variable
gh api repos/CrisisTextLine/hermes/environments/<new-account>/variables \
  -X POST \
  -f name=GH_AWS_ROLE \
  -f value="arn:aws:iam::<account-id>:role/hermes-<region>-github-actions"
```

---

### PR 2: Remaining Resources via CI

After the manual step, CI can authenticate. Re-run the failed checks on PR 1, or if already merged, the push-to-main apply will create the remaining resources:

- S3 state bucket (`hermes-<env>-terraform-state`)
- Spacelift deploy role (`hermes-<env>-spacelift-deploy`)
- KMS key (if `enable_kms_encryption = true`)

If you used `-target` in the manual step, CI will detect the remaining resources and plan/apply them automatically.

---

### PR 3: Spacelift Stack Config (optional, as needed)

Once the bootstrap is complete, you can create Spacelift stacks that use the new account's deploy role. This is typically done in a separate PR that adds stack definitions and Terraform configs for the actual infrastructure.

---

## Common Gotchas

### OIDC provider already exists

If another service (e.g., chimera, TRM) already created a GitHub OIDC provider in the account, you'll get:

```
EntityAlreadyExists: Provider with url https://token.actions.githubusercontent.com already exists.
```

Fix: Set `create_oidc_provider = false` in `terraform.tfvars`. The OIDC provider is per-account (not per-repo). Repo-level scoping is handled by each IAM role's trust policy.

### S3 bucket policy rejects non-existent principals

If you try to update the shared-infra bucket policy before creating the GHA role in the target account:

```
MalformedPolicy: Invalid principal in policy
```

Fix: Create the GHA role first (Part A), then update the bucket policy (Part B).

### Two-profile authentication pattern

Bootstrap operations need two sets of AWS credentials simultaneously:

| What | Profile | Purpose |
|------|---------|---------|
| `AWS_PROFILE` env var | `shared-infra` | S3 backend for state read/write |
| `-var aws_profile=` | target account | AWS provider for resource creation |

```bash
# This is the standard pattern:
AWS_PROFILE=shared-infra tofu plan -var aws_profile=<target-account>
```

### CI plan vs apply behavior

- **PRs:** CI runs `tofu plan` only
- **Push to main:** CI runs `tofu apply`
- **workflow_dispatch:** Runs plan only (gated by `event_name == 'push'`)

## Reference: Existing Bootstraps

| Account | ID | Region | GHA Role |
|---------|----|--------|----------|
| shared-infra | 905418297396 | us-east-1 | `hermes-us-east-1-github-actions` |
| preprod | 533267194638 | us-east-1 | `hermes-us-east-1-github-actions` |
| prod | 471112657116 | us-east-1 | `hermes-us-east-1-github-actions` |
| ctl-databricks | 135624721198 | us-east-1 | `hermes-us-east-1-github-actions` |
| data-sandbox | 851725615284 | us-east-1 | `hermes-data-sandbox-github-actions` |
| us-staging | 092841053073 | us-east-1 | `hermes-us-east-1-github-actions` |
| ca-primary | 347084598518 | ca-central-1 | `hermes-ca-central-1-github-actions` |
| uk-primary | 115258851062 | eu-west-2 | `hermes-eu-west-2-github-actions` |
