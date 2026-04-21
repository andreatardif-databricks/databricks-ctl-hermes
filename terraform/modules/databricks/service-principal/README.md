# Databricks Service Principal Module

Creates a Databricks service principal and, optionally, the authentication
material consumers need to act as that principal in CI/CD, Lambdas, DAB
deployments, and cross-workspace automation.

## Overview

The module provisions:

- A `databricks_service_principal` in the target workspace.
- Optional membership in the workspace's `can-use-pat` group (required for OBO
  tokens).
- Authentication material for one of two methods (see below): an OBO token
  **or** an OAuth M2M client secret.
- Optional write of the resulting credential to AWS Secrets Manager at a
  caller-provided ARN.
- ACL rules on the service principal itself and on any `run_as` service
  principals the SP needs to impersonate for DAB deployments.

## Authentication methods

The `auth_method` variable selects how the SP authenticates. Both modes are
first-class and will remain supported — there is no plan to remove OBO after
the OAuth M2M migration (DATA-2005) completes.

### `auth_method = "obo"` (default)

Legacy on-behalf-of PAT token flow. Creates `databricks_obo_token` and, when
`store_token_in_secrets_manager = true`, writes the raw token string to
`secret_manager_arn_for_sp_token`. This is the historical behavior; defaulting
to `"obo"` keeps existing callers non-breaking.

Pick `"obo"` when:

- The consumer only understands a bare PAT string (legacy integrations).
- Rotation cadence is slow enough that the brief gap during re-create is
  acceptable.

### `auth_method = "oauth_m2m"`

OAuth machine-to-machine client credentials, the method Databricks now
recommends over PATs. Creates `databricks_service_principal_secret` and, when
`store_token_in_secrets_manager = true`, writes a JSON payload to the same
Secrets Manager ARN.

Pick `"oauth_m2m"` when:

- The consumer uses the Databricks SDK (which refreshes access tokens
  automatically, every hour).
- You want zero-downtime rotation (see the rotation model below).

## Dual-secret provisioning (OAuth M2M)

When `auth_method = "oauth_m2m"`, two secret objects are kept in sync by
Terraform — hence "dual-secret":

1. **Databricks side** — `databricks_service_principal_secret.this`. This is
   the OAuth client secret bound to the service principal on the Databricks
   account. The `client_secret` value is only visible at creation time;
   Terraform captures it in state and propagates it to step 2.
2. **AWS Secrets Manager side** — `aws_secretsmanager_secret_version.oauth_m2m`
   writes a JSON payload to `secret_manager_arn_for_sp_token`:

   ```json
   {
     "workspace_host": "https://dbc-xxxx.cloud.databricks.com",
     "application_id": "<sp-application-id>",
     "client_id":      "<sp-application-id>",
     "client_secret":  "<oauth-client-secret>"
   }
   ```

   `application_id` and `client_id` hold the same value and are emitted under
   both keys so consumers can match on whichever field they already expect.
   `workspace_host` is required in this mode — Terraform fails with a
   precondition if it is empty.

The Secrets Manager ARN contract is the same as OBO: callers continue to pass
a single `secret_manager_arn_for_sp_token` and read it back from the same
path. Only the value shape changes from a bare token string to the JSON object
above. Consumer code must be updated to parse the JSON when a given SP is
flipped to `oauth_m2m`.

## 5-concurrent-secrets rotation model

Databricks allows up to **5 OAuth client secrets** to coexist on a single
service principal. This cap is what makes zero-downtime rotation possible and
is the main operational reason for preferring `oauth_m2m` over `obo`.

The rotation pattern is:

1. Create a new OAuth secret on the SP alongside the existing one. Both are
   valid simultaneously.
2. Update the Secrets Manager payload (or whichever distribution channel the
   consumer uses) to expose the new `client_secret`.
3. Wait for consumers to pick up the new secret. The Databricks SDK refreshes
   its cached access token on its own schedule, but you can bound this with a
   deploy/restart of each consumer.
4. Revoke the old OAuth secret once no consumer is using it.

Because step 1 adds a secret rather than replacing one, there is no window in
which the SP has no valid credential. Contrast with OBO, where
`databricks_obo_token` only supports one token at a time: re-running
`terraform apply` destroys the old token before creating the new one, producing
a brief HTTP 403 window for any in-flight request.

The module today emits a single secret; multi-secret rotation is performed
out-of-band (for example, by temporarily pointing a second module instance at
the same SP, or by managing the extra secret through the Databricks CLI/UI
during the rotation window). Automating this within the module is out of scope
for DATA-2070; see DATA-2005 for the broader migration plan.

## Method coexistence

The two auth methods are mutually exclusive on a given module instance — the
`count` expressions on the OBO and OAuth resources are gated on
`auth_method`, so flipping the flag destroys one set of resources and creates
the other. Plan any such flip as a deliberate migration for that specific SP,
not an in-place toggle: the consumer must be ready to read the new secret
shape before the apply lands.

Across the codebase, different SPs can sit in different modes indefinitely.
OBO is not deprecated by this module — it is retained for the integrations
that still need a bare PAT, and both paths will continue to receive
maintenance.

## References

- Parent initiative: [DATA-2070](https://crisistextline.atlassian.net/browse/DATA-2070) — shared module OAuth M2M support.
- Migration program: [DATA-2005](https://crisistextline.atlassian.net/browse/DATA-2005) — OBO → OAuth M2M across all SPs.
- [Databricks: OAuth M2M authorization](https://docs.databricks.com/aws/en/dev-tools/auth/oauth-m2m)
- [Databricks: PAT authentication (legacy)](https://docs.databricks.com/aws/en/dev-tools/auth/pat)
