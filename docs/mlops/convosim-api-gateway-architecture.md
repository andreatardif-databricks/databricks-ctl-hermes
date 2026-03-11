# Conversation Simulator API Gateway Architecture

## Context and Problem Statement

The Conversation Simulator Lambda Function URL changes every time there's a new deployment, requiring upstream teams (VLM, Chimera) to re-integrate with a new URL. We need a **stable URL** that remains constant regardless of backend changes, and supports future requirements like API keys and rate limiting per consumer.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                                    Cloudflare DNS                                       │
│  ┌───────────────────────────────────────────────────────────────────────────────────┐  │
│  │  api.ai-services-dev.crisistextline.org → CNAME → API Gateway (ACM cert for TLS)  │  │
│  └───────────────────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────────────────┘
                                          │ HTTPS
                                          ▼
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                         AWS Account: preprod (dev/staging only)                         │
│  ┌─────────────────────────────────────────────────────────────────────────────────┐    │
│  │  API Gateway (REST API) — Explicit Route Definitions                           │    │
│  │  Custom Domain: https://api.ai-services-dev.crisistextline.org                  │    │
│  │  Stage: dev │ Integration: AWS_PROXY → Lambda (invoke ARN)                      │    │
│  │  Routes: POST /api/v1/*, POST /api/v2/* (no {proxy+} catch-all)                │    │
│  └──────────────────────────────────┬──────────────────────────────────────────────┘    │
│                                     │ AWS_PROXY (direct invocation, no public URL)      │
│                                     ▼                                                   │
│  ┌─────────────────────────────────────────────────────────────────────────────────┐    │
│  │  Conversation Simulator Lambda (no Function URL, no public endpoint)            │    │
│  │  - Handler: router_v2.main (dispatch table, API Gateway validates routes)       │    │
│  │  - Auth handled by API Gateway (API Keys + Usage Plans)                         │    │
│  │  - Only defined routes reach Lambda; undefined paths get 403 at gateway         │    │
│  └──────────────────────────────────┬──────────────────────────────────────────────┘    │
│                                     │                                                   │
│  ┌──────────────────────────────────▼──────────────────────────────────────────────┐    │
│  │  Databricks Serving Endpoints (ctl-dev workspace)                               │    │
│  └─────────────────────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## Environment Isolation Architecture

Each AWS account's API Gateway should **only have access to Lambdas within the same environment boundary**:

| AWS Account | API Gateway Stages | Lambda Access | Databricks Workspace |
|-------------|-------------------|---------------|----------------------|
| **preprod** | dev, staging | Dev/Staging Lambdas only | ctl-dev |
| **prod** | prod | Prod Lambda only | ctl-prod |

### Implementation Status

> **Preprod Lambda Deployed** ✅
>
> The preprod Lambda has been deployed to the preprod AWS account as part of [DATA-1674](https://crisistextline.atlassian.net/browse/DATA-1674).
> - Lambda function: `preprod-convosim-api-router`
> - Handler: `router_v2.main`
> - Terraform: `terraform/accounts/preprod/shared-infrastructure/convosim_lambda.tf`
>
> **AWS_PROXY Integration** ✅
>
> API Gateway now invokes the Lambda directly via `AWS_PROXY` integration as part of [DATA-1675](https://crisistextline.atlassian.net/browse/DATA-1675).
> - Lambda Function URL disabled (no public endpoint)
> - API Gateway has `aws_lambda_permission` to invoke the Lambda
> - No stage variables needed (Lambda ARN passed directly)
>
> **CORS Setup** ✅
>
> CORS is handled at API Gateway and Lambda response level as part of [DATA-1675](https://crisistextline.atlassian.net/browse/DATA-1675).
> - OPTIONS preflight handled by MOCK integration at API Gateway (avoids Lambda invocation)
> - Lambda injects CORS headers into all responses via `_with_cors()` helper
> - Gateway Responses (4xx/5xx) include `Access-Control-Allow-Origin: *`
> - `Access-Control-Allow-Credentials` removed (not needed with `Allow-Origin: *`)
>
> **API Gateway API Keys** ✅
>
> Authentication moved from Lambda to API Gateway level as part of [DATA-1675](https://crisistextline.atlassian.net/browse/DATA-1675).
> - API Keys + Usage Plans enforce auth at the gateway (Lambda no longer handles auth)
> - `api_key_required = true` on the `ANY` method; `OPTIONS` remains unauthenticated for CORS preflight
> - Usage plan provides built-in throttling (default: 100 rps, 200 burst)
> - Unauthorized requests (missing/invalid `x-api-key`) get 403 before Lambda is invoked
> - Lambda IAM permissions for `router_api_key` SSM param and Secrets Manager secret removed
> - Terraform: `terraform/modules/api-gateway/main.tf` (API key resources), `terraform/accounts/preprod/shared-infrastructure/main.tf` (key wiring)
>
> **Explicit Route Definitions** ✅
>
> Routing moved from Lambda to API Gateway as part of [DATA-1675](https://crisistextline.atlassian.net/browse/DATA-1675).
> - `{proxy+}` catch-all replaced with explicit route resources per path/method
> - API Gateway validates routes and methods before invoking Lambda; undefined paths get 403
> - CORS OPTIONS handled per leaf route via MOCK integration
> - `api_key_required = true` enforced on each explicit method (not just a single `ANY`)
> - Router v2 simplified to dispatch dict with exact path matching (no `path.startswith()` or method checks)
> - Module backward compatible: omitting `routes` variable keeps the `{proxy+}` catch-all
> - Terraform: `terraform/modules/api-gateway/main.tf` (route resources), `terraform/accounts/preprod/shared-infrastructure/main.tf` (route list)
> **API Key Secrets Manager Persistence** ✅
>
> API Gateway API key values are persisted to Secrets Manager so CI workflows and consumers can retrieve them without Terraform output access.
> - Opt-in via `api_key_secret_name_prefix` variable on the `api-gateway` module
> - Secret naming convention: `{prefix}/{key-name}` → e.g., `convosim/api-gateway/keys/dataeng-dev-key`
> - One `aws_secretsmanager_secret` + `aws_secretsmanager_secret_version` per API key
> - Old Lambda-level auth resources removed: `router_api_key_secret` (Secrets Manager) and `router_api_key_arn` (SSM Parameter)
> - Terraform: `terraform/modules/api-gateway/main.tf` (Secrets Manager resources), `terraform/accounts/preprod/shared-infrastructure/main.tf` (`api_key_secret_name_prefix = "convosim/api-gateway/keys"`)
>
> **Prod Lambda Migration Pending**
>
> Prod account Lambda deployment is still pending.
> Once deployed, prod account will have its own Lambda connecting to ctl-prod Databricks workspace.

---

## Custom Domain with Cloudflare DNS

### Environment-Specific Domains

| Environment | Domain |
|-------------|--------|
| Dev | `api.ai-services-dev.crisistextline.org` |
| Staging | `api.ai-services-stg.crisistextline.org` (future) |
| Prod | `api.ai-services-prod.crisistextline.org` (future) |

### DNS Configuration

| Record | Type | Value | Proxied | Purpose |
|--------|------|-------|---------|---------|
| `_acme-challenge.api.ai-services-dev` | CNAME | `{validation}.acm-validations.aws` | No | ACM certificate DNS validation |
| `api.ai-services-dev` | CNAME | `{id}.execute-api.us-east-1.amazonaws.com` | No | Route traffic to API Gateway |

**Why `proxied = false`?**
- ACM validation requires direct DNS resolution (no Cloudflare proxy)
- Can enable `proxied = true` later to add Cloudflare CDN/WAF protection

### Terraform Resources

| Resource | Purpose |
|----------|---------|
| `acm-certificate` module | Creates ACM certificate with DNS validation |
| `cloudflare_dns_record` resource | Creates DNS records in Cloudflare (inline) |
| `api-gateway-custom-domain` module | Creates API Gateway custom domain with base path mapping |
| `aws_lambda_permission` resource | Allows API Gateway to invoke the Lambda (inside `api-gateway` module) |
| `aws_api_gateway_resource.route` | One resource per path segment in the route tree (explicit routing) |
| `aws_api_gateway_method.route` | POST method per explicit route |
| `aws_api_gateway_integration.route` | AWS_PROXY integration per explicit route |
| `aws_api_gateway_method.route_options` | OPTIONS method per leaf route (CORS preflight) |
| `aws_api_gateway_integration.route_options` | MOCK integration for OPTIONS per leaf route |
| `aws_api_gateway_api_key` resource | API keys for consumer authentication |
| `aws_api_gateway_usage_plan` resource | Usage plan with throttle/quota settings |
| `aws_api_gateway_usage_plan_key` resource | Links API keys to the usage plan |
| `aws_secretsmanager_secret` resource | Stores API key values in Secrets Manager (opt-in via `api_key_secret_name_prefix`) |
| `aws_secretsmanager_secret_version` resource | Writes the API key value into the secret |

**Configuration:** `terraform/accounts/preprod/shared-infrastructure/cloudflare_dns.tf`

---

## API Gateway URL Format

```
https://api.ai-services-dev.crisistextline.org/{path}
```

| Component | Stability | Notes |
|-----------|-----------|-------|
| `api.ai-services-dev.crisistextline.org` | **Stable** | Never changes unless explicitly modified |
| `{path}` | **Variable** | Application-level paths (e.g., `/api/v1/texter_simulator`) |

---

## Architecture Decisions

### 1. REST API vs HTTP API

**Decision:** Use REST API (not HTTP API)

| Feature | REST API | HTTP API |
|---------|----------|----------|
| **API Keys** | Supported | Not supported |
| **Usage Plans** | Supported | Not supported |
| **AWS WAF Integration** | Supported | Not supported |
| **Cost** | $3.50/million | $1.00/million |

REST API chosen for API keys and rate limiting per consumer (now implemented).

### 2. AWS_PROXY vs HTTP_PROXY Integration

**Decision:** Use `AWS_PROXY` (Lambda proxy integration) instead of `HTTP_PROXY`

| Aspect | HTTP_PROXY (previous) | AWS_PROXY (current) |
|--------|----------------------|---------------------|
| **Invocation** | Via public Lambda Function URL | Direct Lambda invoke ARN |
| **Network path** | API Gateway → public internet → Lambda URL | API Gateway → Lambda (AWS internal) |
| **Lambda Function URL** | Required (public, `auth_type=NONE`) | Not needed (disabled) |
| **Stage variables** | `lambda_host` per stage | Not needed (single Lambda ARN) |
| **Event format** | HTTP API payload format 2.0 | REST API proxy event (`path`, `httpMethod`) |
| **Security** | Lambda publicly accessible | Lambda only invocable via API Gateway |

This change required a new router (`router_v2.py`) to handle the REST API proxy event format.

### 3. Lambda Router v2

**Decision:** New `router_v2.py` handler for AWS_PROXY event format

The original `router.py` was designed for HTTP API payload format 2.0 (using `rawPath` and `requestContext.http.method`). Router v2 targets the REST API proxy integration format:

- Reads `path` and `httpMethod` from the event (REST API format)
- Handles base64 body decoding (`isBase64Encoded`)
- Strips the stage prefix (e.g., `/dev`) that API Gateway prepends to paths
- Uses a dispatch dictionary with exact path matching (API Gateway validates routes and methods upstream)
- Injects CORS headers into all responses (`_with_cors()` helper and `_response()` builder)
- Authentication is handled at the API Gateway level (API Keys + Usage Plans); the Lambda assumes all requests are pre-authorized
- Includes a safety-net 404 with warning log for unexpected paths (should never be hit)

**Routes:**

| Path | Method | Handler |
|------|--------|---------|
| `/api/v1/texter_simulator` | POST | Dummy v1 response |
| `/api/v2/texter_simulator` | POST | `bl_texter_simulator` |
| `/api/v1/summary/invocation` | POST | `bl_summaries` |
| `/api/v1/texter_simulator_training` | POST | `bl_training_final_assessment` |
| `/api/v1/message_monitoring` | POST | `bl_message_monitoring` |
| `/api/v1/conversation_monitoring` | POST | `bl_conversation_monitoring` |

**Handler:** `router_v2.main`
**Source:** `lambdas/endpoint_api/router_v2.py`

### 4. CORS Configuration

**Decision:** Dual-layer CORS handling — API Gateway for preflight, Lambda for responses

With `AWS_PROXY` integration, API Gateway passes the Lambda response directly to the client. CORS is handled at two layers:

**Layer 1 — OPTIONS preflight (API Gateway MOCK integration):**
- `OPTIONS` requests are handled by a `MOCK` integration at the API Gateway level
- Returns `Access-Control-Allow-Origin: *`, `Access-Control-Allow-Methods: POST, GET, OPTIONS`, `Access-Control-Allow-Headers: *`
- Avoids invoking Lambda for every browser preflight request (cost savings)

**Layer 2 — Actual responses (Lambda):**
- Router v2 injects CORS headers (`Access-Control-Allow-Origin: *`, etc.) into every Lambda response via `_with_cors()` helper
- Downstream handler responses also get CORS headers injected

**Layer 3 — Gateway error responses (4xx/5xx):**
- API Gateway Gateway Responses include `Access-Control-Allow-Origin: *` for errors that never reach Lambda (e.g., throttling, malformed requests)

The Lambda Function URL CORS configuration is no longer used (Function URL is disabled).

### 5. API Gateway API Keys

**Decision:** Authentication enforced at API Gateway via API Keys + Usage Plans

- Replaces previous Lambda-level auth (Bearer/Basic tokens with Secrets Manager lookup)
- `api_key_required = true` on each explicit route method (e.g., POST); clients send `x-api-key` header
- `OPTIONS` method remains unauthenticated (CORS preflight must work without keys)
- Usage plan provides throttling (default: 100 rps steady, 200 burst) and optional quotas
- Per-client keys enable individual tracking, revocation, and rate limiting
- Unauthorized requests rejected at the gateway with 403 (Lambda never invoked)
- API key resources managed in `terraform/modules/api-gateway/main.tf` via `var.api_keys`
- Gateway Responses (4xx) include CORS headers so browsers receive properly headered 403s
- API key values persisted to Secrets Manager (opt-in via `api_key_secret_name_prefix`) for CI/consumer access
- Secret naming: `convosim/api-gateway/keys/{key-name}` (e.g., `convosim/api-gateway/keys/dataeng-dev-key`)
- Old Lambda-level auth resources (`convosim/lambda/router_api_key` secret, `/convosim/lambda/router_api_key_arn` SSM param) removed

### 6. Integration Timeout

**Decision:** Default API Gateway timeout (29 seconds max for REST API)

- Databricks model endpoints can take 5-20 seconds for inference
- For longer operations, use async pattern (return job ID, poll for results)

### 7. CloudWatch Logging

**Decision:** Enable access logs for all stages, 30-day retention

- Log Group: `/aws/apigateway/convosim-api/{stage}`
- IAM Role: Account-wide CloudWatch role (see [API Gateway CloudWatch IAM Role](./api-gateway-cloudwatch-iam-role.md))

### 8. Deployment Lifecycle

**Decision:** SHA1 hash triggers + create-before-destroy lifecycle

- Zero-downtime deployments (stage switch is atomic)
- URL remains stable for normal config changes

**Spacelift Stack:** `hermes-preprod-shared-infrastructure`

### 9. Explicit Route Definitions (replacing `{proxy+}`)

**Decision:** Define explicit routes in API Gateway instead of using a `{proxy+}` catch-all

| Aspect | `{proxy+}` catch-all (previous) | Explicit routes (current) |
|--------|--------------------------------|--------------------------|
| **Route validation** | Lambda validates path/method | API Gateway validates before invoking Lambda |
| **Undefined paths** | Reach Lambda, get 404 from router | Rejected at gateway with 403 (Lambda never invoked) |
| **Method enforcement** | Lambda checks `httpMethod == "POST"` | API Gateway only allows defined methods |
| **CORS OPTIONS** | Single OPTIONS on `{proxy+}` | Per-route OPTIONS on each leaf path |
| **Adding routes** | Lambda code change only | Terraform + Lambda code change (see below) |
| **Cost** | Lambda invoked for invalid requests | Invalid requests blocked at gateway (no Lambda cost) |
| **Backward compatibility** | N/A | Module defaults to `{proxy+}` when `routes = []` |

The `api-gateway` module accepts an optional `routes` variable. When non-empty, it:
1. Disables the `{proxy+}` resource, `ANY` method, and proxy CORS resources (via `count = 0`)
2. Builds a path segment tree from the flat route list (e.g., `api/v1/summary/invocation` creates resources for `api`, `api/v1`, `api/v1/summary`, `api/v1/summary/invocation`)
3. Creates a method + AWS_PROXY integration per route
4. Creates OPTIONS + MOCK integration per leaf path for CORS preflight
5. Enforces `api_key_required` on each route method

**Rollback:** Remove the `routes` parameter from the module call to restore `{proxy+}` behavior.

---

## How to Add a New API Route

When a new API endpoint is needed, follow these steps:

### Step 1: Create the business logic handler

Create a new handler module under `lambdas/endpoint_api/` following the existing pattern (e.g., `bl_message_monitoring`). The handler should expose a `function_handler(event, workspace, aws_region)` function.

### Step 2: Add the route to API Gateway (Terraform)

In `terraform/accounts/preprod/shared-infrastructure/main.tf`, add the new route to the `routes` list in the `convosim_api_gateway` module:

```hcl
routes = [
  # ... existing routes ...
  { path = "api/v1/your_new_endpoint", method = "POST" },
]
```

The path should **not** have a leading slash. The `api-gateway` module automatically creates:
- API Gateway resource(s) for each path segment
- The method (e.g., POST) with `api_key_required`
- AWS_PROXY integration to the Lambda
- OPTIONS method with MOCK integration for CORS preflight

### Step 3: Add the route to the Lambda dispatch table

In `lambdas/endpoint_api/router_v2.py`:

1. Import the new handler:
   ```python
   import bl_your_new_endpoint.main as bl_your_new_endpoint
   ```

2. Add an entry to the `dispatch` dictionary in `main()`:
   ```python
   dispatch = {
       # ... existing routes ...
       f"/{BASE_URI_PREFIX}/v1/your_new_endpoint": lambda: bl_your_new_endpoint.function_handler(event=event, workspace=workspace, aws_region=aws_region),
   }
   ```

### Step 4: Deploy

1. **Terraform** — Run the Spacelift stack (`hermes-preprod-shared-infrastructure`) to create the new API Gateway resources
2. **Lambda** — Deploy the updated Lambda code via the GitHub Actions workflow

Both steps can run in any order. If API Gateway is deployed first, requests to the new path will reach Lambda but get a 404 until the Lambda code is updated. If Lambda is deployed first, the new dispatch entry is inert until API Gateway starts routing to it.

### Step 5: Verify

- Test the new endpoint: `curl -X POST -H "x-api-key: <key>" https://api.ai-services-dev.crisistextline.org/api/v1/your_new_endpoint`
- Confirm undefined paths still return 403 from API Gateway

---

## Open Questions

| Topic | Current State | Future Option |
|-------|---------------|---------------|
| Private API Gateway | Public (REGIONAL) | Make PRIVATE (requires VPC) |
| AWS WAF | None | DDoS protection, IP filtering |
| CORS Origins | `Access-Control-Allow-Origin: *` | Restrict to known frontends |
| Router v1 cleanup | `router.py` still exists alongside `router_v2.py` | Remove `router.py` once migration is confirmed |
| Per-consumer rate limits | Shared usage plan for all keys | Separate usage plans per consumer if needed |
