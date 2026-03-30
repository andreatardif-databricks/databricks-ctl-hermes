# ConvoSim API Gateway Architecture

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
│  │  API Gateway (REST API) — Explicit Route Definitions                            │    │
│  │  Custom Domain: https://api.ai-services-dev.crisistextline.org                  │    │
│  │  Stage: dev │ Integration: AWS_PROXY → Lambda (invoke ARN)                      │    │
│  │  Routes: POST /api/v1/*, POST /api/v2/* (no {proxy+} catch-all)                 │    │
│  └──────────────────────────────────┬──────────────────────────────────────────────┘    │
│                                     │ AWS_PROXY (direct invocation, no public URL)      │
│                                     ▼                                                   │
│  ┌─────────────────────────────────────────────────────────────────────────────────┐    │
│  │  Conversation Simulator Lambda (no Function URL, no public endpoint)            │    │
│  │  - Handler: router_v2.main → core_router.dispatch()                             │    │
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

---

## Custom Domain with Cloudflare DNS

### Environment-Specific Domains

| Environment | Domain |
|-------------|--------|
| Dev | `api.ai-services-dev.crisistextline.org` |
| Prod | `api.ai-services-prod.crisistextline.org` (future) |

### DNS Configuration

| Record | Type | Value | Proxied | Purpose |
|--------|------|-------|---------|---------|
| `_acme-challenge.api.ai-services-dev` | CNAME | `{validation}.acm-validations.aws` | No | ACM certificate DNS validation |
| `api.ai-services-dev` | CNAME | `{id}.execute-api.us-east-1.amazonaws.com` | No | Route traffic to API Gateway |

**Why `proxied = false`?**
- ACM validation requires direct DNS resolution (no Cloudflare proxy)
- Can enable `proxied = true` later to add Cloudflare CDN/WAF protection

### Terraform Configuration

| Component | Path |
|-----------|------|
| API Gateway module | `terraform/modules/api-gateway/` |
| Custom domain + DNS | `terraform/accounts/preprod/shared-infrastructure/cloudflare_dns.tf` |
| API Gateway instance | `terraform/accounts/preprod/shared-infrastructure/main.tf` |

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

### 3. Lambda Router v2 + Core Router

**Decision:** `router_v2.py` handles the API Gateway event format, `core_router.py` handles shared routing logic

`router_v2.py` (entry point for API Gateway REST API):
- Reads `path` and `httpMethod` from the event (REST API format)
- Handles base64 body decoding (`isBase64Encoded`)
- Strips the stage prefix (e.g., `/dev`) that API Gateway prepends to paths
- Injects CORS headers into all responses (`_with_cors()` helper and `_response()` builder)
- Delegates to `core_router.dispatch()` for routing and credential resolution

`core_router.py` (shared dispatch):
- Maintains the `ROUTES` dispatch table mapping paths to business logic modules
- Resolves SSM parameter paths based on style (`v1` or `v2`)
- Retrieves endpoint credentials (URL + OBO token) from SSM + Secrets Manager
- Dispatches to the appropriate `function_handler` with injected credentials

Authentication is handled at the API Gateway level (API Keys + Usage Plans); the Lambda assumes all requests are pre-authorized.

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
**Source:** `lambdas/endpoint_api/router_v2.py`, `lambdas/endpoint_api/core_router.py`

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

**Decision:** Access and execution logs with 3-day retention, forwarded to Datadog

- **Access logs:** `/aws/apigateway/convosim-api/{stage}` — one per stage, always created
- **Execution logs:** `API-Gateway-Execution-Logs_{rest-api-id}/{stage}` — only for stages with `logging_level != "OFF"`
- **Retention:** 3 days (both access and execution logs)
- **IAM Role:** Account-wide CloudWatch role managed by TRM essential stack (`api-gateway-cloudwatch-logs-writer`)
- **Datadog forwarding:** When `datadog_forwarder_name` is set, subscription filters forward both access and execution logs to the Datadog Forwarder Lambda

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

Create a new handler module under `lambdas/endpoint_api/` following the existing pattern (e.g., `bl_message_monitoring`). The handler should expose a `function_handler` function:

```python
def function_handler(*, app_request, endpoint_url, endpoint_bearer_token) -> dict:
    # Process request and return response dict with statusCode, headers, body
```

For handlers that don't need Databricks credentials (like `bl_conversation_monitoring`):

```python
def function_handler(*, app_request) -> dict:
    # Process request using only the app_request data
```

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

In `lambdas/endpoint_api/core_router.py`:

1. Import the new handler:
   ```python
   import bl_your_new_endpoint.main as bl_your_new_endpoint
   ```

2. Add an entry to the `ROUTES` dictionary:
   ```python
   ROUTES = {
       # ... existing routes ...
       f"/{BASE_URI_PREFIX}/v1/your_new_endpoint": {
           "module": "bl_your_new_endpoint",
           "module_key": "your_endpoint",  # key into _SSM_TEMPLATES (None if no credentials)
       },
   }
   ```

3. If the endpoint needs Databricks credentials, add SSM template entries to `_SSM_TEMPLATES` for the appropriate style(s).

### Step 4: Deploy

1. **Terraform** — Run the Spacelift stack (`hermes-preprod-shared-infrastructure`) to create the new API Gateway resources
2. **Lambda** — Deploy the updated Lambda code via the GitHub Actions workflow

Both steps can run in any order. If API Gateway is deployed first, requests to the new path will reach Lambda but get a 404 until the Lambda code is updated. If Lambda is deployed first, the new dispatch entry is inert until API Gateway starts routing to it.

### Step 5: Verify

- Test the new endpoint: `curl -X POST -H "x-api-key: <key>" https://api.ai-services-dev.crisistextline.org/api/v1/your_new_endpoint`
- Confirm undefined paths still return 403 from API Gateway

---

## Related Documentation

| Document | Location | Description |
|----------|----------|-------------|
| Deploy/Release Decoupling | `forge/docs/mlops/convosim-deploy-release-decoupling.md` | Lambda versioning + alias setup, operational guide for Data Eng and VLM, architecture decisions |
| API Consumer Guide | `hermes/docs/mlops/convosim-api-consumer-guide.md` | How to integrate with the ConvoSim API |

---

## Open Questions

| Topic | Current State | Future Option |
|-------|---------------|---------------|
| Private API Gateway | Public (REGIONAL) | Make PRIVATE (requires VPC) |
| AWS WAF | None | DDoS protection, IP filtering |
| CORS Origins | `Access-Control-Allow-Origin: *` | Restrict to known frontends |
| Router v1 cleanup | `router.py` still exists alongside `router_v2.py` | Remove `router.py` once ctl-databricks Lambda is decommissioned |
| Per-consumer rate limits | Shared usage plan for all keys | Separate usage plans per consumer if needed |
