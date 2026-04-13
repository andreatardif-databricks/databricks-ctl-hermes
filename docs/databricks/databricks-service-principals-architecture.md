# Databricks Service Principals: Access Control and Architecture

## Purpose

Document how we create, configure, and manage Databricks Service Principals across our workspaces — including the reusable Terraform module, access control rule sets, OBO token lifecycle, and known pitfalls in CI/CD environments.

For Databricks identity model fundamentals (users, groups, SPs, account vs workspace scoping, SCIM, OAuth M2M), see the [Databricks documentation](https://docs.databricks.com/en/admin/users-groups/service-principals.html).

### Relationship to Existing Docs

| Document | What it covers | Boundary |
|----------|---------------|----------|
| [`databricks-run-as-service-principal-architecture.md`](databricks-run-as-service-principal-architecture.md) | Two-SP pattern (deploy vs run-as), bootstrap vs accounts layer, `for_each` Terraform pattern | Covers _how we deploy_ SPs. This doc covers _how the module works_ and _how access control is wired_. |
| [`databricks-service-credentials-architecture.md`](databricks-service-credentials-architecture.md) | Unity Catalog Service Credentials for AWS Secrets Manager access | Covers how SPs authenticate to AWS services. This doc covers SP identity and access control. |
| [`databricks-permissions-refactor-proposal.md`](databricks-permissions-refactor-proposal.md) | Role-based permission matrix for catalog/schema grants | Covers catalog-level permissions. This doc covers SP-level access control rule sets. |

---

## Our Service Principal Categories

We use three categories of SPs, each with a distinct purpose:

| Category | Example | OBO Token | `servicePrincipal.user` on run-as SPs | Purpose |
|----------|---------|-----------|---------------------------------------|---------|
| **Deploy SP** | `github-actions` | Yes — stored in Secrets Manager | Yes — needs to set `run_as` in DABs | CI/CD identity for deploying bundles and pipelines |
| **Run-As SP** | `us-east-1-salesforce`, `us-east-1-alchemer` | No | N/A (it _is_ the run-as target) | Runtime identity for DLT pipelines/jobs, owns data access |
| **Endpoint SP** | `us-east-1-texter_simulator_api_router`, `us-east-1-message_monitoring` | Yes — Lambda needs it for API calls | No | Authenticates Lambda → Databricks serving endpoint calls |

### How They Relate

```
GitHub Actions                                         DLT Pipeline Runtime
     │                                                        │
     │  authenticates with OBO token                          │  runs as
     ▼                                                        ▼
┌─────────────────────┐   servicePrincipal.user   ┌────────────────────────┐
│  Deploy SP          │ ────────────────────────► │  Run-As SP             │
│  (github-actions)   │   "can set run_as to      │  (salesforce)          │
│                     │    this SP in DABs"       │                        │
│  Deploys bundles    │                           │  Has: catalog grants,  │
│  Does NOT run jobs  │                           │  storage credentials   │
└─────────────────────┘                           └────────────────────────┘

Lambda (ConvoSim API Router)
     │
     │  authenticates with OBO token
     ▼
┌─────────────────────────────────┐
│  Endpoint SP                    │
│  (texter_simulator_api_router)  │
│                                 │
│  Has: CAN_QUERY on serving      │
│  endpoint                       │
└─────────────────────────────────┘
```

---

## The `service-principal` Module

**Path:** `terraform/modules/databricks/service-principal/`

This is the reusable module that creates all our SPs. It handles SP creation, optional OBO token generation, access control rule sets, and run-as SP bindings in a single module.

### What It Creates

| Resource | Condition | Purpose |
|----------|-----------|---------|
| `databricks_service_principal.this` | Always | The SP itself |
| `databricks_group_member.pat_group` | `add_to_pat_group = true` | Adds SP to `{workspace}-{region}-can-use-pat` group (required for OBO tokens) |
| `databricks_obo_token.this` | `create_obo_token = true` | OBO token for the SP |
| `aws_secretsmanager_secret_version.obo_token` | `store_token_in_secrets_manager = true` | Stores OBO token in Secrets Manager |
| `databricks_access_control_rule_set.service_principal_rule_set` | `databricks_access_control_rule_set` not empty | Who gets `servicePrincipal.user` ON this SP |
| `databricks_access_control_rule_set.run_as_sp_permissions` | `run_as_service_principal_ids` not empty | Grants this SP `servicePrincipal.user` on OTHER (run-as) SPs |

### Key Variables by SP Category

| Variable | Deploy SP | Run-As SP | Endpoint SP |
|----------|-----------|-----------|-------------|
| `add_to_pat_group` | `true` | `false` | `true` |
| `create_obo_token` | `true` | `false` | `true` |
| `store_token_in_secrets_manager` | depends | `false` | `true` |
| `allow_cluster_create` | `true` | `true` | `false` (default) |
| `grant_current_user_user_role` | `false` | `false` | `false` |
| `run_as_service_principal_ids` | map of run-as SPs | `{}` | `{}` |
| `databricks_access_control_rule_set` | `data-eng` group + run-as SP + deploy SP | `[]` | `data-eng` group |

---

## Access Control Rule Sets

Each SP has an access control rule set that defines who can act as that SP (`servicePrincipal.user`). The module manages two types of rule sets:

### 1. Rule Set ON This SP (`service_principal_rule_set`)

Controls who gets `servicePrincipal.user` on the SP being created. Set via `databricks_access_control_rule_set` variable.

```
┌────────────────────────────────────────────────────────────┐
│  Rule Set ON: github-actions deploy SP                     │
├────────────────────────────────────────────────────────────┤
│  Principal                │  Role                          │
│  ─────────────────────────┼──────────────────────────────  │
│  group/data-eng           │  servicePrincipal.user         │
│  sp/hermes-run-as         │  servicePrincipal.user         │
│  sp/github-actions        │  servicePrincipal.user         │
└────────────────────────────────────────────────────────────┘
```

### 2. Rule Sets ON Run-As SPs (`run_as_sp_permissions`)

Controls who gets `servicePrincipal.user` on the run-as SPs that this deploy SP needs to impersonate. Set via `run_as_service_principal_ids` + `run_as_sp_additional_principals`.

```
┌────────────────────────────────────────────────────────────┐
│  Rule Set ON: salesforce run-as SP                         │
├────────────────────────────────────────────────────────────┤
│  Principal                │  Role                          │
│  ─────────────────────────┼──────────────────────────────  │
│  sp/github-actions-deploy │  servicePrincipal.user         │
│  sp/github-actions        │  servicePrincipal.user         │
│  group/data-eng           │  servicePrincipal.user         │
└────────────────────────────────────────────────────────────┘
```

The `run_as_sp_additional_principals` variable exists because Databricks uses a PUT-based API for rule sets — **a single resource must define the complete set of grants**. If two separate `databricks_access_control_rule_set` resources target the same SP, the last one applied overwrites the other.

### Management vs Usage

| Permission Type | What It Controls | Who Has It |
|----------------|-----------------|------------|
| **Management** | Create, update, delete the SP | Terraform executor (Spacelift) — implicit via provider auth |
| **Usage** (`servicePrincipal.user`) | Act as / impersonate the SP | Deploy SP, `data-eng` group — explicit via rule set |

These are separate concerns. The Terraform executor does not need `servicePrincipal.user` — it manages SPs through the provider's API credentials, not by impersonating them.

---

## The `grant_current_user_user_role` Problem

**Context:** [DATA-1962](https://crisistextline.atlassian.net/browse/DATA-1962)

The module has a `grant_current_user_user_role` variable that, when `true`, auto-injects the Terraform executor's identity (`data.databricks_current_user.me`) into the SP's access control rule set.

### Why It Existed

When running Terraform locally, developers needed `servicePrincipal.user` to test DAB deployments with `run_as`. Auto-granting the current user was a convenience shortcut.

### Why It Breaks in CI/CD

`databricks_current_user.me` resolves to whoever runs `terraform plan`:

| Executor | Resolves To |
|----------|------------|
| Developer A locally | `users/devA@crisistextline.org` |
| Developer B locally | `users/devB@crisistextline.org` |
| Spacelift | `users/spaceliftUser@crisistextline.org` (shared PAT) |

This makes plans **non-deterministic** — every executor produces a different diff on the access control rule set.

### Resolution (DATA-2000)

Change the module default from `true` to `false` in `terraform/modules/databricks/service-principal/variables.tf`. After auditing all 15 invocations:

- **0** explicitly set `true` — nobody needs it
- **9** relied on the default — will see desired diffs removing executor identity
- **6** already explicitly set `false` — no change

For local DAB development, developers get `servicePrincipal.user` through the `data-eng` group grant on run-as SPs (via `run_as_sp_additional_principals`), not through `grant_current_user_user_role`.

---

## OBO Token Lifecycle

### How OBO Tokens Flow

```
Terraform Apply
     │
     │ 1. Creates SP + OBO token
     │ 2. Stores token in Secrets Manager
     ▼
┌─────────────────────────┐
│  AWS Secrets Manager    │
│                         │
│  {workspace}/api/v2/    │
│  {endpoint}/service-    │
│  principal-token        │
└────────────┬────────────┘
             │
             │ 3. Read at runtime
             ▼
┌─────────────────────────┐     4. API call with token   ┌───────────────────┐
│  GitHub Actions /       │ ───────────────────────────► │  Databricks       │
│  Lambda                 │                              │  Workspace        │
│                         │ ◄─────────────────────────── │                   │
│                         │     5. Authenticated as SP   │                   │
└─────────────────────────┘                              └───────────────────┘
```

### Token Configuration

| Variable | Default | What It Controls |
|----------|---------|-----------------|
| `create_obo_token` | `true` | Whether to generate an OBO token at all |
| `obo_token_lifetime_seconds` | `31536000` (1 year) | Token expiry — `0` means no expiration |
| `store_token_in_secrets_manager` | `false` | Whether to push token to a Secrets Manager secret |
| `secret_manager_arn_for_sp_token` | `""` | Target secret ARN (must exist first) |
| `add_to_pat_group` | `true` | Required for OBO tokens — adds SP to `{workspace}-{region}-can-use-pat` group |

### Token Rotation

OBO tokens are currently set to 1-year lifetime. Rotation is manual: re-run Terraform to regenerate the token and update Secrets Manager. The `ignore_secret_changes = true` flag on secret modules prevents Terraform from reverting externally rotated values.

---
