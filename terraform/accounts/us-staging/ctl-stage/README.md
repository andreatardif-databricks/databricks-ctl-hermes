# ctl-stage Databricks Workspace

This folder manages the ctl-stage Databricks workspace deployed in the us-staging AWS account.

## Cross-Account Architecture

Unlike other workspaces (e.g., ctl-dev, ctl-datascience) where all resources live in the same AWS account, ctl-stage has a **cross-account architecture**:

| Component | AWS Account | Account ID |
|-----------|-------------|------------|
| Databricks workspace + secrets | us-staging | 092841053073 |
| user-base Spacelift stack | ctl-databricks | 135624721198 |

### Why Cross-Account?

The `user-base` module in `terraform-root-modules` configures Okta integration, user groups, and instance profiles for Databricks workspaces. All workspace configurations in `terraform-root-modules` run under the **ctl-databricks** account's `iac-deployer` role via Spacelift.

However, ctl-stage workspace and its automation token secret are created in **us-staging** (this folder). This creates a cross-account access requirement:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        terraform-root-modules                                │
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │  user-base Spacelift Stack                                           │   │
│  │  Role: arn:aws:iam::135624721198:role/cicd/iac-deployer             │   │
│  │                                                                      │   │
│  │  Needs to read:                                                      │   │
│  │  - Workspace automation token (for Databricks API access)            │   │
│  └───────────────────────────┬──────────────────────────────────────────┘   │
│                              │                                               │
└──────────────────────────────┼───────────────────────────────────────────────┘
                               │
                               │ Cross-account access
                               ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                            hermes (this repo)                                │
│                        us-staging (092841053073)                             │
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │  Secret: databricks/workspace-tf-tokens/ctl-stage-us-east-1          │   │
│  │  KMS Key: ctl-stage-workspace-secrets                                │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Cross-Account Access Requirements

For the `iac-deployer` role in ctl-databricks to read secrets from us-staging, **two things are required**:

### 1. Secret Resource Policy

The secret must have a resource policy allowing the external role to call `GetSecretValue`:

```hcl
cross_account_read_principals = [
  "arn:aws:iam::135624721198:role/cicd/iac-deployer"
]
```

### 2. Customer Managed KMS Key (CMK)

AWS Secrets Manager's default KMS key (`aws/secretsmanager`) is AWS-managed and **does not support cross-account access**. You'll get this error if you try:

```
InvalidRequestException: You can't access a secret from a different AWS account
if you encrypt the secret with the default KMS service key.
```

A Customer Managed Key with a key policy allowing the external role to decrypt is required:

```hcl
module "workspace_secrets_key" {
  source = "../../../modules/kms"

  cross_account_decrypt_arns = [
    "arn:aws:iam::135624721198:role/cicd/iac-deployer"
  ]
}
```

## Comparison with Other Workspaces

| Workspace | Workspace Account | Secret Account | Cross-Account? |
|-----------|-------------------|----------------|----------------|
| ctl-dev | ctl-databricks | ctl-databricks | No |
| ctl-datascience | ctl-databricks | ctl-databricks | No |
| ctl-stage | us-staging | us-staging | Yes (user-base runs in ctl-databricks) |

For ctl-dev and ctl-datascience, the secrets are in the same account where user-base runs, so no cross-account configuration is needed.

## Resources Created

| Resource | Purpose |
|----------|---------|
| `module.workspace_secrets_key` | KMS CMK with cross-account decrypt policy |
| `module.workspace_automation_token` | Databricks workspace token in Secrets Manager |
| `module.workspace_library_bucket` | S3 bucket for workspace libraries |
| `module.workspace_library_bucket_policy` | IAM policy for library bucket access |

## Related PRs

- PR #222: Added secret resource policy for cross-account read access
- PR #225: Added CMK for cross-account secret decryption
