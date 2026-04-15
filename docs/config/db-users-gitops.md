# Database User Management — GitOps Runbook

Database users on Aurora MySQL clusters are managed declaratively via `db-users.yaml` files and the `sync-db-users` GitHub Actions workflow. This document explains how to add a new user, update existing grants, and verify changes safely.

## Overview

The `sync-db-users` workflow watches for changes to any `db-users.yaml` file under `terraform/accounts/**/`. When one of these files changes on `main`, the workflow automatically applies the declared users to the target cluster using the RDS Data API — no bastion, no VPN, no direct MySQL connection.

```
db-users.yaml  →  PR + CODEOWNERS review  →  merge to main
                                                    ↓
                                          sync-db-users GHA triggers
                                                    ↓
                                         .github/actions/sync-db-users
                                                    ↓
                                         RDS Data API → Aurora MySQL
```

## How the Workflow Connects to the Cluster

The `cluster:` field in `db-users.yaml` is a plain RDS cluster identifier string. The workflow does not use any hardcoded connection strings. At runtime, the composite action calls `aws rds describe-db-clusters` to resolve everything it needs:

```
db-users.yaml
  cluster: platform-db-us-east-1-dev
        │
        ▼
  aws rds describe-db-clusters --db-cluster-identifier platform-db-us-east-1-dev
        │
        ├─ DBClusterArn              → --resource-arn on every rds-data call
        ├─ MasterUserSecret.SecretArn → --secret-arn (admin auth for RDS Data API)
        └─ Endpoint                  → used only to build DSN for pipeline_rw_native users
```

The `MasterUserSecret` is the RDS-managed, auto-rotating master user secret (requires `manage_master_user_password = true` on the cluster). If this secret is absent, the workflow hard-fails. The workflow uses it solely as credentials for the RDS Data API — it is never exposed or stored.

> **Note:** `terraform/accounts/us-staging/shared-infrastructure/main.tf` provisions a separate secret at `hermes/rds-admin/platform-db-dev`. That secret is for manual/tooling access and is **not** used by the GHA. Do not confuse the two.

The Aurora clusters themselves are not defined in this repo. They are external clusters referenced only by identifier. The `data "aws_rds_cluster"` blocks in Terraform exist only to read the cluster's `cluster_resource_id` for building IAM policy ARNs — they do not create or manage the clusters.

## Active Clusters

| db-users.yaml path | Cluster | Account | GitHub Environment |
|---|---|---|---|
| `terraform/accounts/preprod/platformdb-test/db-users.yaml` | `hermes-platformdb-test` | preprod | `preprod` |
| `terraform/accounts/us-staging/platform-db-dev/db-users.yaml` | `platform-db-us-east-1-dev` | us-staging | `us-staging` |

## Role Types

| role_type | MySQL grants | Auth method | Notes |
|---|---|---|---|
| `cdc_readonly` | SELECT, LOCK TABLES, REPLICATION SLAVE, REPLICATION CLIENT, FLUSH_TABLES | IAM | Also sets binlog retention to 24h. Use for Redpanda CDC pipelines. |
| `pipeline_rw` | SELECT, INSERT, UPDATE, DELETE | IAM | Write access. Must specify a real database scope — `*.*` is not allowed. |
| `pipeline_rw_native` | SELECT, INSERT, UPDATE, DELETE | Password (mysql_native_password) | Same as `pipeline_rw` but password auth. DSN stored in Secrets Manager. Use only when the client cannot do IAM auth. |
| `readonly` | SELECT | IAM | Read-only access. Safe default for humans and tools that only read. |

---

## How to Add a New User

The process depends on the `auth` type of the user you're adding.

| auth | PRs needed | Reason |
|---|---|---|
| `iam` | 1 | No pre-work. Merge `db-users.yaml` change, GHA handles everything. |
| `native` | 2 | Secrets Manager secret must exist before the GHA runs. Provision it via TF first. |

---

### IAM auth user (single PR)

Using `platform-db-us-east-1-dev` (us-staging) as an example.

**Step 1 — Edit `db-users.yaml`**

Open `terraform/accounts/us-staging/platform-db-dev/db-users.yaml` and add an entry under `users:`:

```yaml
cluster: platform-db-us-east-1-dev
engine: aurora-mysql
environment: us-staging

users:
  redpanda_cdc_ro:
    role_type: cdc_readonly
    scope: "*.*"
    auth: iam
    description: "Redpanda Connect CDC pipeline - reads binlog for change data capture"

  your_new_user:                        # ← add here
    role_type: readonly                 # pick from the role types table above
    scope: "*.*"                        # use "mydb.*" for write roles
    auth: iam
    description: "Short description of what this user is for"
```

For `pipeline_rw_native`, also include the `secret` field pointing to an existing Secrets Manager secret that will hold the DSN:

```yaml
  synthetic_pipeline:
    role_type: pipeline_rw_native
    scope: "ctl.*"
    auth: native
    secret: hermes-us-staging-synthetic-pipeline-dsn
    description: "Synthetic data write pipeline, native auth"
```

**Step 2 — Open a PR**

Commit the change, push your branch, and open a PR. CODEOWNERS will be automatically requested for review on any change to a `db-users.yaml` file.

**Step 3 — Dry-run to verify (optional but recommended)**

Before merging, you can preview the SQL that would execute:

1. Go to **Actions → Sync Database Users → Run workflow**
2. Fill in:
   - `db_users_path`: `terraform/accounts/us-staging/platform-db-dev/db-users.yaml`
   - `environment`: `us-staging`
   - `dry_run`: `true` (default)
3. Check the job summary — it shows every `CREATE USER` and `GRANT` statement without executing them.

**Step 4 — Merge**

After CODEOWNERS approval, merge to `main`. The `sync-db-users` workflow triggers automatically, detects the changed file, and applies it.

What the workflow executes for an IAM user:

```sql
CREATE USER IF NOT EXISTS 'your_new_user'@'%' IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS';
GRANT SELECT ON *.* TO 'your_new_user'@'%';
```

For a `cdc_readonly` user, it additionally runs:

```sql
CALL mysql.rds_set_configuration('binlog retention hours', 24);
FLUSH PRIVILEGES;
```

---

### Native auth user (two PRs)

The `sync-db-users` GHA calls `put-secret-value` to write the generated password into Secrets Manager — it does **not** call `create-secret`. If the secret doesn't exist when the GHA runs, the sync fails. You must provision the secret shell via Terraform before merging the `db-users.yaml` change.

**PR 1 — provision the secret shell in `shared-infrastructure`**

Add a module block to `terraform/accounts/us-staging/shared-infrastructure/main.tf` under the `# RDS USER DSN SECRETS` section, following the existing pattern:

```hcl
module "my_new_user_dsn" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "hermes-us-staging-<username>-dsn"
  secret_description = "DSN for <username> on platform-db-us-east-1-dev. Value written by sync-db-users GHA."
  kms_key_id         = module.rds_admin_kms_key.key_arn

  secret_value          = "PLACEHOLDER"
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "rds-user-dsn"
  common_tags = merge(var.common_tags, {
    Cluster   = "platform-db-us-east-1-dev"
    DBUser    = "<username>"
    ManagedBy = "sync-db-users-gha"
  })
}
```

`ignore_secret_changes = true` is critical — it ensures Terraform never overwrites the DSN that the GHA writes in.

`module.rds_admin_kms_key` already grants `kms:Decrypt` to the GHA role (`hermes-us-east-1-github-actions`), so no additional IAM changes are needed.

Merge PR 1, then apply in Spacelift:
1. Go to Spacelift → `hermes-us-staging-shared-infrastructure` → review the plan → confirm apply
2. Note: `autodeploy = false` on this stack — it will not apply automatically on merge
3. Verify the secret exists before proceeding: `aws secretsmanager describe-secret --secret-id hermes-us-staging-<username>-dsn --region us-east-1`

**PR 2 — add the user to `db-users.yaml`**

Add the user entry with `auth: native` and the `secret:` field pointing to the secret you just created:

```yaml
  my_new_user:
    role_type: cdc_readonly        # or pipeline_rw_native, readonly, etc.
    scope: "*.*"
    auth: native
    secret: hermes-us-staging-<username>-dsn
    description: "..."
```

Merge PR 2 → `sync-db-users` triggers automatically → creates the MySQL user → writes the DSN into Secrets Manager.

Retrieve the DSN after the GHA completes:

```bash
aws secretsmanager get-secret-value \
  --secret-id "hermes-us-staging-<username>-dsn" \
  --query SecretString \
  --output text \
  --region us-east-1 \
  --profile us-staging-sso-developer
# → username:<password>@tcp(<endpoint>:3306)/<database>
```

---

## How to Update Grants on an Existing User

The sync is idempotent — every run re-applies all `GRANT` statements to all declared users. To change a user's permissions, update the `role_type` or `scope` in the YAML and merge via PR.

**Example: extend scope from one table to the full database**

```yaml
  reporting_pipeline:
    role_type: pipeline_rw
    scope: "ctl.*"        # was "ctl.reporting_log.*" — now full database
    auth: iam
    description: "Reporting pipeline, expanded to full ctl schema"
```

On merge, the sync re-applies:

```sql
GRANT SELECT, INSERT, UPDATE, DELETE ON ctl.* TO 'reporting_pipeline'@'%';
```

> **Note on reducing permissions:** MySQL `GRANT` is additive — the GHA does not issue `REVOKE`. If you are narrowing a user's access (e.g., downgrading from `pipeline_rw` to `readonly`), you must manually `REVOKE` the old grants. Use `workflow_dispatch` on `sync-db-users` or connect via the RDS console. After the revoke, the next sync will re-apply only the grants declared in the YAML.

---

## Workflow Trigger Reference

```
On push to main (automatic):
  paths: terraform/accounts/**/db-users.yaml
  → detect-changes job diffs HEAD~1..HEAD to find changed files
  → sync-on-push job fans out one job per changed file
  → dry_run: false

On workflow_dispatch (manual):
  inputs: db_users_path, environment, dry_run
  → sync-manual job runs directly
  → dry_run: true by default
```

The `environment` in the job determines which `GH_AWS_ROLE` is used. The role must have permissions to call `rds:DescribeDBClusters` and `rds-data:ExecuteStatement` on the target cluster.

---

## Constraints

- **Write roles require a scoped database.** `scope: "*.*"` is blocked for `pipeline_rw` and `pipeline_rw_native`. Use `mydb.*` or a more specific pattern.
- **Native auth requires a two-PR deployment.** The GHA calls `put-secret-value` (update), not `create-secret`. The Secrets Manager secret must exist before the `db-users.yaml` PR merges or the sync will fail. Provision the secret via Terraform in `shared-infrastructure/main.tf` (PR 1 → Spacelift apply → confirm), then merge the YAML change (PR 2). See the native auth section above.
- **GRANT is additive.** Updating the YAML adds grants but does not remove old ones. Manual `REVOKE` is required to reduce access.
- **Environment is parsed from the file path.** The workflow extracts the environment as the third path segment: `terraform/accounts/{environment}/...`. Place `db-users.yaml` files only at this standard depth.
