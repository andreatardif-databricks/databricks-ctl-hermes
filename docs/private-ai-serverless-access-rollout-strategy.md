# Option A Rollout Strategy: Serverless Private AI Access (ctl-dev + external contractors)

## Goal

Enable Databricks Serverless compute in `ctl-dev` and `ctl-contractors` to call Private AI through **AWS PrivateLink + NCC** with minimal blast radius and clear rollback points.

This strategy assumes the Private AI service remains private (no public ALB path) and that Option A is the approved target architecture.

---

## Architecture (Option A: PrivateLink + NCC)

This section captures the target architecture we discussed and validated during design exploration.

### High-Level Topology

```mermaid
flowchart LR
	subgraph WS1[Databricks Workspace: ctl-dev]
		S1[Serverless Compute]
	end

	subgraph WS2[Databricks Workspace: ctl-contractors]
		S2[Serverless Compute]
	end

	subgraph DBX[Databricks Account Connectivity]
		NCC[Network Connectivity Config]
		RULE[Private Endpoint Rule]
	end

	subgraph AWS[AWS ctl-databricks Account]
		VPCE[VPC Interface Endpoint]
		VPCE_SVC[VPC Endpoint Service]
		NLB[Internal Network Load Balancer]
		ECS[Private AI ECS Service]
	end

	S1 --> NCC
	S2 --> NCC
	NCC --> RULE
	RULE --> VPCE
	VPCE --> VPCE_SVC
	VPCE_SVC --> NLB
	NLB --> ECS
```

### Control Plane and Data Plane Responsibilities

| Plane | Component | Responsibility |
|------|-----------|----------------|
| Control plane | `aws_vpc_endpoint_service` (AWS) | Publishes the private service backed by NLB |
| Control plane | `databricks_mws_network_connectivity_config` (Databricks) | Defines account-level network connectivity container |
| Control plane | `databricks_mws_ncc_private_endpoint_rule` (Databricks) | Associates NCC with the AWS endpoint service |
| Control plane | `databricks_mws_ncc_binding` (Databricks) | Binds NCC to a specific workspace |
| Data plane | NLB -> ECS Private AI | Carries HTTPS request/response traffic for scrubber calls |

### End-to-End Request Flow

1. Serverless workload in `ctl-dev` or `ctl-contractors` calls the configured Private AI URL.
2. Workspace uses its NCC binding to route through the Databricks private endpoint rule.
3. Databricks resolves/uses the AWS interface endpoint connected to the published endpoint service.
4. Endpoint service forwards traffic to the internal NLB.
5. NLB forwards to Private AI ECS tasks.
6. Response returns along the same private path.

### Security and Isolation Model

- Private AI remains private (no public ALB exposure introduced).
- Endpoint service access is restricted via explicit allowed principal ARNs.
- Workspace access is controlled by NCC bindings (workspace-scoped enablement).
- `ctl-dev` and `ctl-contractors` can be enabled independently to preserve blast-radius control.

### Why This Design Was Chosen

- PrivateLink is required for private, serverless-compatible connectivity to VPC-only services.
- NLB is required because endpoint services cannot be backed by ALB.
- NCC gives clean Databricks-side control over which workspaces can consume the private service.
- The architecture is additive and reversible, supporting canary rollout and fast rollback.

---

## Repositories in Scope

1. `terraform-root-module` (network + endpoint service infrastructure)
2. `hermes` (Databricks account/workspace connectivity: NCC + endpoint rules + bindings)
3. `alchemy` (pipeline/application endpoint usage + rollout flags where needed)
4. contractor-owned workload repos (if any direct Private AI callers outside `alchemy`)

---

## PR Sequence (merge/apply order)

## PR-1 — terraform-root-module: expose Private AI via NLB endpoint service

**Repo:** `terraform-root-module`  
**Purpose:** Build the PrivateLink producer side.

### Scope
- Ensure Private AI is fronted by NLB (switch from ALB where appropriate, or add dedicated NLB if ALB must stay).
- Add `aws_vpc_endpoint_service` for Private AI.
- Allow Databricks serverless principal(s) required by Databricks private endpoint consumption.
- Add outputs for endpoint service name (and related IDs needed by downstream repos).

### Why first
No Databricks NCC rule can be created until the VPC endpoint service exists.

### Merge/apply gate
- Plan shows NLB + endpoint service resources as expected.
- Endpoint service is available and discoverable in AWS.
- No unintended changes to unrelated shared infra.

### Rollback
- Revert PR and apply to remove endpoint service/NLB changes.

---

## PR-2 — hermes: enable NCC path for ctl-dev only (canary)

**Repo:** `hermes`  
**Purpose:** Validate end-to-end with smallest user impact.

### Scope
- Create (or reuse) NCC in `ctl-databricks` account-level shared infrastructure.
- Create `databricks_mws_ncc_private_endpoint_rule` targeting PR-1 endpoint service.
- Bind NCC to `ctl-dev` workspace only.
- Wire required variables/remote-state inputs for endpoint service name.

### Why second
This is the first consumer of the PrivateLink producer and provides a controlled canary before touching contractors.

### Merge/apply gate
- Databricks NCC rule status reaches active/established.
- Serverless notebook/job in `ctl-dev` successfully calls Private AI.
- Existing classic compute path remains functional.

### Rollback
- Remove NCC binding from `ctl-dev` (fastest rollback).
- If needed, remove private endpoint rule in a follow-up revert.

---

## PR-3 — hermes: extend NCC binding to ctl-contractors

**Repo:** `hermes`  
**Purpose:** Bring external contractor workspace onto the same pattern after canary success.

### Scope
- Add NCC binding for `ctl-contractors` workspace (same NCC or dedicated NCC per your account policy).
- Add any workspace-specific network/firewall allowlist updates needed for endpoint FQDN/traffic path.

### Why third
Separates contractor blast radius from initial canary and gives a clean go/no-go checkpoint.

### Merge/apply gate
- Contractor serverless smoke test succeeds against Private AI.
- No regression for `ctl-dev` serverless calls.

### Rollback
- Remove `ctl-contractors` binding only; keep `ctl-dev` stable.

---

## PR-4 — alchemy: switch/confirm runtime endpoint usage and safety toggles

**Repo:** `alchemy`  
**Purpose:** Ensure application/pipeline configs use the PrivateLink-ready endpoint path intentionally.

### Scope
- Confirm `privateai_url` points to the endpoint consistent with Option A design.
- Add/update environment-specific config knobs if phased rollout is needed.
- Add/update smoke checks around PII scrubber call path where practical.

### Why fourth
Application cutover should happen only after network path is proven in both workspaces.

### Merge/apply gate
- Pipeline-level smoke run passes in `ctl-dev`.
- Contractor workload smoke run passes (if managed via `alchemy`, otherwise in repo-specific PR below).

### Rollback
- Revert endpoint/config toggle to prior URL/path.

---

## PR-5 — Contractor workload repos (only if they call Private AI directly)

**Repo:** contractor-specific repos  
**Purpose:** Align any direct callers that are not managed by `alchemy`.

### Scope
- Update service endpoint config.
- Add minimal connection health check / alerting.

### Why last
Keeps platform connectivity rollout decoupled from workload-specific application changes.

---

## Deployment Runbook (high level)

1. Apply PR-1 in `terraform-root-module` and verify endpoint service readiness.
2. Apply PR-2 in `hermes` and run `ctl-dev` serverless smoke tests.
3. Apply PR-3 in `hermes` and run `ctl-contractors` smoke tests.
4. Apply PR-4 in `alchemy` and validate pipeline execution.
5. Apply PR-5 in any contractor repo still using direct calls/config.

---

## Dependency Matrix

- `PR-2` depends on `PR-1` outputs.
- `PR-3` depends on successful canary validation in `PR-2`.
- `PR-4` depends on successful network validation from `PR-2` and `PR-3`.
- `PR-5` depends on workspace readiness (`PR-3`) and application decision from `PR-4`.

---

## Validation Checklist per Stage

- Serverless connectivity test: HTTPS call to Private AI succeeds from target workspace.
- Functional check: PII scrubber request/response works for representative payload.
- Latency check: compare against baseline to catch routing anomalies.
- Observability: error rate, timeout rate, and request volume dashboards are stable.
- Security check: no public ingress introduced; endpoint remains private.

---

## Suggested PR Naming

- `terraform-root-module`: `feat(private-ai): add privatelink endpoint service for serverless access`
- `hermes` PR-2: `feat(databricks): bind ctl-dev workspace to private-ai NCC endpoint`
- `hermes` PR-3: `feat(databricks): bind ctl-contractors workspace to private-ai NCC endpoint`
- `alchemy`: `feat(private-ai): align scrubber endpoint with privatelink path`

---

## Notes

- Keep `ctl-dev` and `ctl-contractors` rollout as separate PRs/checkpoints even if technically mergeable together.
- Prefer reversible, additive infrastructure changes first; defer destructive refactors until post-cutover stabilization.
- If ALB consumers still exist, run dual-LB temporarily and remove ALB dependencies in a separate cleanup PR after stability window.

---

## Detailed Implementation Notes

## Ownership and Reviewers

| PR | Primary Owner | Required Reviewers | Approval Focus |
|----|---------------|--------------------|----------------|
| PR-1 | Platform Infra | Network/Security + Databricks Platform | PrivateLink producer correctness, no public exposure |
| PR-2 | Databricks Platform | Platform Infra + Data Platform | NCC rule correctness, ctl-dev canary validation |
| PR-3 | Databricks Platform | Security + Contractor Platform Owner | Contractor workspace isolation and connectivity |
| PR-4 | Data Platform (`alchemy`) | Databricks Platform + Service Owner | Runtime endpoint behavior and failure handling |
| PR-5 | Contractor Repo Owner | Databricks Platform | Direct caller compatibility and observability |

## PR-1 Detailed Acceptance Criteria

- NLB target health is healthy across all intended AZs.
- Endpoint service state is available and published for consumer use.
- Allowed principals are scoped to intended Databricks serverless identities only.
- Existing ALB consumers (if any) remain functional during transition window.
- Terraform outputs include stable service-name value for downstream reference.

## PR-2 Detailed Acceptance Criteria (ctl-dev canary)

- NCC object exists in intended Databricks account/region.
- Private endpoint rule reaches established/active without manual retries.
- Binding is present only for ctl-dev in this PR.
- At least one serverless job/notebook test proves end-to-end Private AI call path.
- Failure mode is verified (for example, invalid token/request still returns expected app-level error, not network timeout).

## PR-3 Detailed Acceptance Criteria (ctl-contractors)

- Contractors workspace receives binding without modifying ctl-dev behavior.
- Contractor traffic reaches Private AI over private path with no public ingress change.
- Contractor smoke tests include representative payload size/shape.
- Access policies remain least-privilege and workspace-scoped.

## PR-4 / PR-5 Detailed Acceptance Criteria (application repos)

- Endpoint configuration is environment-scoped and clearly documented.
- Retries/timeouts align with Private AI SLO expectations.
- Error logs include enough context for triage (workspace/env/request class) without sensitive payload leakage.
- Rollback flag or config path is documented and tested.

---

## Evidence Required Before Promoting to Next PR

For each stage, attach these artifacts in the PR description or comments:

1. Infrastructure evidence (plan/apply summary screenshot or log snippet).
2. Connectivity evidence (serverless runtime success output).
3. Functional evidence (PII scrubber request/response outcome).
4. Safety evidence (no public ingress introduced, SG/firewall unchanged unless intended).
5. Observability evidence (error/latency graph before vs after).

Promotion rule: do not merge/apply the next PR until the prior PR has all five evidence items.

---

## Change Management and Communication

## Rollout Windows

- Prefer low-traffic deployment windows for PR-2 and PR-3.
- Keep at least one business day between contractor enablement (PR-3) and broad workload cutovers (PR-4/PR-5), unless urgency requires accelerated rollout.

## Stakeholder Notifications

- Pre-change: notify Platform Infra, Databricks Platform, Security, and contractor leads.
- Post-change: share verification summary, known caveats, and rollback path.
- Incident path: define escalation channel and on-call owner before PR-2 apply.

## Freeze Conditions

Pause rollout if any of the following occur:

- NCC endpoint rule does not stabilize after expected propagation time.
- Serverless success rate drops below agreed threshold.
- Private AI timeout or 5xx rate materially increases from baseline.
- Unexpected route exposure or policy drift is detected.

---

## Risk Register

| Risk | Stage | Impact | Mitigation |
|------|-------|--------|------------|
| Endpoint service misconfiguration | PR-1 | Blocks all downstream work | Validate with isolated plan/apply and explicit output checks |
| Databricks propagation delay | PR-2/PR-3 | False-negative test outcomes | Add waiting/retry window before declaring failure |
| Workspace-specific firewall mismatch | PR-3 | Contractors fail while ctl-dev passes | Validate workspace-specific allowlist/routing before apply |
| Runtime config drift in callers | PR-4/PR-5 | Partial adoption, intermittent failures | Use env-scoped config and explicit smoke test per caller |
| Hidden ALB dependency | PR-1+ | Regression in legacy consumers | Run dual-LB period and remove legacy usage in follow-up PR |

---

## Suggested PR Description Template

Use this template for each PR to keep reviews consistent:

### Summary
- What changed
- Why this change is needed now

### Scope
- In-scope files/modules
- Explicit out-of-scope items

### Dependency and Order
- Previous PR dependency
- Next PR enabled by this change

### Validation
- Infra validation
- Connectivity validation
- Functional validation
- Observability checks

### Rollback
- Immediate rollback action
- Fallback behavior after rollback

### Risk Notes
- Known risks
- Mitigations applied
