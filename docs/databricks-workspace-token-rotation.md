# Databricks Workspace Token Rotation

This document explains how the workspace automation token rotation works for `ctl-stage`, why it was built this way, and what is required to keep it functioning.

## Background

The Databricks workspace used by Terraform needs a PAT (Personal Access Token) to authenticate against the workspace-level API. Previously this token lived inside the `databricks_mws_workspaces` resource as an inline `token {}` block. That made it impossible to rotate the token without recreating the entire workspace, which would cause downtime.

The refactoring decoupled the token from the workspace by introducing two new Terraform resources: `time_rotating.workspace_token` and `databricks_token.workspace_automation`. Together they allow the token to be replaced on a schedule without touching the workspace at all.

## How it works

### Resources involved

```
time_rotating.workspace_token        (hashicorp/time)
  rotation_days = 30
  |
  | rotation_rfc3339 attribute changes after 30 days
  v
databricks_token.workspace_automation  (databricks provider)
  lifetime_seconds = 35 days
  replace_triggered_by = [time_rotating.workspace_token.rotation_rfc3339]
  |
  | token_value (new value written to state)
  v
module.workspace_automation_token      (aws-secret-manager)
  secret: databricks/workspace-tf-tokens/ctl-stage-us-east-1
  ignore_secret_changes = false        <- Terraform always writes the latest value
```

### Sequence on a rotation apply

1. `time_rotating.workspace_token` is evaluated. If 30 days have passed since the resource was last replaced, Terraform marks it for replacement and updates `rotation_rfc3339`.
2. Because `databricks_token.workspace_automation` declares `replace_triggered_by = [time_rotating.workspace_token.rotation_rfc3339]`, Terraform schedules a replacement of the token: it creates the new token first, then destroys the old one.
3. The new `token_value` flows into `module.workspace_automation_token`, which writes a new version of the secret `databricks/workspace-tf-tokens/ctl-stage-us-east-1` in AWS Secrets Manager.
4. Any downstream stack that reads the secret (for example, bootstrap stacks in `terraform/bootstrap/ctl-databricks/`) will pick up the new token on their next run.

### Token lifetime vs rotation interval

| Setting | Value | Reason |
|---|---|---|
| `time_rotating.rotation_days` | 30 | Rotation schedule |
| `databricks_token.lifetime_seconds` | 35 days | Safety buffer in case an apply is delayed |

The 5-day buffer means that even if Spacelift does not run for a few days after the 30-day window opens, the old token is still valid while the new one is being generated. There is never a gap where no valid token exists.

## Is this automatic or manual?

**It is not fully automatic.** Spacelift is configured with `autodeploy = false` for the `hermes-us-staging-ctl-stage` stack (see `terraform/spacelift/us-staging/multi-account/ctl-stage/terraform.tfvars`). This means Terraform does not apply on every push to `main` without approval.

The rotation only takes effect when a Terraform apply runs. That apply can happen in two ways:

- **Triggered apply in Spacelift** (recommended): After a code change is merged to `main`, the stack in Spacelift will show a pending run. An engineer approves it and the apply runs. If no code changes are merged for 30 days, the rotation will not run automatically.
- **Manual apply from a local machine** (emergency fallback): Run `tofu apply` inside `terraform/accounts/us-staging/ctl-stage/` after authenticating with the correct AWS role.

### What this means in practice

The rotation is driven by Terraform apply runs, not by a clock. The 30-day `time_rotating` window tells Terraform that a token replacement is due, but nothing will actually happen until someone (or a scheduled pipeline) runs an apply.

If your team merges changes to this stack at least once a month, rotation happens naturally. If the stack can go months without code changes, you need either a scheduled Spacelift run or a calendar reminder to manually trigger an apply.

## What happens to the old token when a new one is generated

Terraform follows a create-before-destroy replacement strategy for `databricks_token.workspace_automation`:

1. New token is created in Databricks.
2. State is updated with the new `token_value`.
3. Secrets Manager is updated with the new token value.
4. Old token is deleted in Databricks.

There is a brief window (seconds to a few minutes depending on Terraform execution speed) where both the old and new tokens exist simultaneously in Databricks. Any consumer that reads the secret during this window will get the new token immediately because the secret is updated before the old token is destroyed.

After the apply completes, the old token is deleted by Databricks and becomes invalid. Consumers must re-read the secret to get the new value. They do not need to do anything special because the secret name and structure do not change.

## How to trigger rotation manually

If you need to rotate the token outside of the normal 30-day schedule:

```bash
# From the terraform/accounts/us-staging/ctl-stage/ directory
tofu taint time_rotating.workspace_token
tofu apply
```

Tainting `time_rotating.workspace_token` forces Terraform to treat it as changed, which cascades to replacing `databricks_token.workspace_automation` and updating the secret.

## What needs to happen to keep this working

1. **Apply runs must happen at least once every 35 days.** If no apply runs within the 35-day token lifetime, the token expires and the workspace provider will stop working. Either merge a code change within the window or trigger a manual apply in Spacelift.

2. **The Spacelift stack must retain its AWS integration and IAM role.** The workspace provider authenticates using `client_id` and `client_secret` from the account-level service principal (not a token), so as long as those credentials remain valid the provider will function.

3. **The Secrets Manager secret must not be deleted.** The secret `databricks/workspace-tf-tokens/ctl-stage-us-east-1` is what bootstrap stacks read to authenticate. Its KMS key and cross-account policy must also remain intact.

4. **Downstream stacks must re-read the secret on each run.** Bootstrap stacks in `terraform/bootstrap/ctl-databricks/` read the secret via a `data` source, so they always get the current value on their next apply. No manual update is required on their side after a rotation.

## Files involved

| File | Role |
|---|---|
| `terraform/accounts/us-staging/ctl-stage/token-rotation.tf` | Defines `time_rotating` and `databricks_token` resources |
| `terraform/accounts/us-staging/ctl-stage/workspace-dependencies.tf` | Writes the token to AWS Secrets Manager |
| `terraform/accounts/us-staging/ctl-stage/providers.tf` | Workspace provider uses OAuth M2M, independent of the token |
| `terraform/spacelift/us-staging/multi-account/ctl-stage/` | Spacelift stack configuration (`autodeploy = false`) |
