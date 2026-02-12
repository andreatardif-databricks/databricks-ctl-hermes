# 0008: Manage Datadog Forwarder Subscription Filters in Hermes

* Status: *proposed*
* Date Created: 2026-02-11
* Deciders: Eliseo Moreno, [TBD - need reviewers]
* Informed: Data Engineering
* Related: [ADR-0007: API Gateway Observability with Datadog](0007-api-gateway-observability-with-datadog.md)

## Context

[ADR-0007](0007-api-gateway-observability-with-datadog.md) established that we will forward API Gateway CloudWatch logs to Datadog using a Forwarder Lambda. This ADR decides **where** to manage the subscription filters and Lambda permissions that connect the CloudWatch log groups to the Forwarder.

The Forwarder Lambda is deployed via `terraform-root-modules` through the `essential` module. Its resource policy currently has **no broad CloudWatch permission** — each log group requires an explicit `aws_lambda_permission` with a scoped `source_arn`.

The API Gateway log groups (access + execution) are managed in `hermes` within the `api-gateway` module.

## Decision Drivers

- Operational simplicity: minimize cross-repo dependencies
- Self-contained changes: adding a new API Gateway stage should not require updates in another repo
- Existing patterns: follow (or consciously diverge from) established conventions
- State management: avoid split ownership of resources where possible

## Considered Options

### 1. terraform-root-modules (alongside the Forwarder)

Manage subscription filters and Lambda permissions in `terraform-root-modules`, passing log group ARNs/names to the Forwarder module.

**Existing pattern analysis:** All current uses of `cloudwatch_log_groups_to_forward` are in **legacy-deprecated** modules that call `datadog-logs-forwarder` directly via separate Terragrunt configs. The preprod account uses the `essential` module, which has **never** passed `cloudwatch_log_groups_to_forward` through — it only handles S3 forwarding.

Implementing this option would require either:
- Threading a new variable through the `essential` module (no precedent)
- Creating a second Terragrunt config calling the Forwarder directly (conflicts with the existing Forwarder instance managed by `essential`)

**Pros:**
- All Forwarder-related resources (Lambda, permissions, subscriptions) in one Terraform state
- Follows the legacy-deprecated pattern (though that pattern doesn't apply to the `essential` module setup)

**Cons:**
- Requires threading `cloudwatch_log_groups_to_forward` through 3 module layers (terragrunt.hcl -> essential -> datadog-logs-forwarder) with no existing precedent
- Execution log group names contain the REST API ID (dynamic), requiring hardcoded values or cross-repo data source lookups
- Cross-repo dependency: any new API Gateway stage in hermes requires a corresponding update in terraform-root-modules
- The legacy-deprecated pattern (direct Forwarder invocation) doesn't work in preprod where the Forwarder is managed through `essential`

### 2. hermes (alongside the API Gateway module)

Manage subscription filters and Lambda permissions in `hermes`, looking up the Forwarder Lambda via `data "aws_lambda_function"`.

**Pros:**
- Self-contained: log group ARNs are directly available, no cross-repo dependency
- Adding a new API Gateway stage automatically creates the subscription filters
- Simpler to implement — look up the Forwarder by name
- No changes needed to terraform-root-modules module layers

**Cons:**
- Creates `aws_lambda_permission` on a Lambda whose state is managed in another repo (split ownership)
- If the Forwarder Lambda is ever destroyed/recreated, hermes state would have orphaned permission resources
- Forwarder permissions spread across two repos, reducing operational visibility

## Decision

We will manage the subscription filters and Lambda permissions in **hermes** (Option 2).

The primary reasons:
- **No viable pattern exists** for passing CloudWatch log groups through the `essential` module in `terraform-root-modules`. The existing `cloudwatch_log_groups_to_forward` pattern is only used in legacy-deprecated modules with a different architecture.
- **Self-contained changes** — the API Gateway module directly owns the log groups and can automatically wire them to the Forwarder without cross-repo coordination.
- **Dynamic execution log group names** depend on the REST API ID, which is only available within the hermes Terraform state.

### Implementation

The `api-gateway` module in hermes will:
1. Accept the Forwarder Lambda function name as a variable (e.g., `datadog_forwarder_name`), keeping the module environment-agnostic. The naming convention in TRM is `${account_name}-datadog-logs-forwarder`.
2. Look up the Forwarder Lambda via `data "aws_lambda_function"` using the provided name
3. Create `aws_lambda_permission` resources granting `logs.amazonaws.com` invoke access, scoped to each log group ARN
4. Create `aws_cloudwatch_log_subscription_filter` resources connecting each log group to the Forwarder

**Log groups in scope:** All access log groups (one per stage) and all execution log groups (one per stage where `logging_level != "OFF"`). Every log group managed by the `api-gateway` module is forwarded.

### Assumptions

- **Forwarder Lambda must exist before hermes applies:** The `data "aws_lambda_function"` lookup requires the Forwarder Lambda to already exist in the target account. The Forwarder is deployed via the `essential` module in `terraform-root-modules`, which must run before hermes in Spacelift. This is a non-issue for preprod (Forwarder already exists) but must hold for any future environment. The Forwarder must be deployed through TRM before enabling forwarding in hermes.

### Accepted Risks

- **Split ownership of Lambda permissions:** The Forwarder Lambda's resource policy will have statements managed by two Terraform states. Each `aws_lambda_permission` uses a unique `statement_id`, so they won't conflict.

- **Orphaned state on Forwarder recreation:** If the Forwarder Lambda is destroyed and recreated in `terraform-root-modules`, the `aws_lambda_permission` resources managed by hermes become orphaned in state (they reference the old Lambda). The next hermes apply would fail, requiring manual state cleanup.

  **When can this happen?** The Lambda name is `${aws_account_name}-datadog-logs-forwarder`. Recreation is triggered by changes that Terraform cannot update in-place:
  - **Forwarder version upgrade** that changes runtime or architecture (e.g., upgrading to v5.0.0 switches from `python3.9`/x86_64 to `python3.13`/arm64) — this is the most realistic scenario
  - **Account name change** affecting the function name (very unlikely)

  Note: the Lambda module has **no lifecycle rules** (`create_before_destroy`, `prevent_destroy`), so these changes result in a full destroy/recreate cycle.

  **Impact:** The `data "aws_lambda_function"` lookup in hermes will still resolve (same name), but the orphaned `aws_lambda_permission` resources will cause plan errors. Subscription filters will also need to be recreated since the destination ARN changes.

  **Runbook — if the Forwarder Lambda is recreated in TRM:**
  ```bash
  # 1. Remove orphaned permission and subscription filter resources from hermes state:
  terraform state list | grep 'aws_lambda_permission\|aws_cloudwatch_log_subscription_filter' | grep datadog | xargs -I{} terraform state rm {}
  # 2. Re-apply to recreate permissions and subscriptions against the new Lambda:
  terraform apply
  ```

- **Lambda resource policy size limit (20KB):** Not a concern for a small number of log groups.

## Consequences

### Positive

- No changes required to terraform-root-modules
- New API Gateway stages automatically get Datadog log forwarding
- Simpler implementation with fewer moving parts

### Negative

- Forwarder Lambda permissions visible in many repos
- Team must be aware of the cross-state dependency when modifying the Forwarder Lambda
