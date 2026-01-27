# Conversation Simulator API Gateway Architecture

## Context and Problem Statement

The Conversation Simulator Lambda Function URL changes every time there's a new deployment, requiring upstream teams (VLM, Chimera) to re-integrate with a new URL. We need a **stable URL** that remains constant regardless of backend changes, and supports future requirements like API keys and rate limiting per consumer.

## Architecture Overview (Current State)

> **Note:** This diagram shows the **current temporary architecture** where Lambdas live in `ctl-databricks` account.
> See [Environment Isolation Architecture](#environment-isolation-architecture) for the **target architecture**.

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                         AWS Account: preprod (dev/staging only)                         │
│  ┌─────────────────────────────────────────────────────────┐                            │
│  │         API Gateway (REST API)                          │                            │
│  │  URL: https://{api-id}.execute-api.us-east-1.amazon...  │                            │
│  │                                                         │                            │
│  │          ┌──────────┐   ┌──────────┐                    │  ┌──────────────────────┐  │
│  │          │   /dev   │   │ /staging │   Stages           │  │ CloudWatch Logs      │  │
│  │          └────┬─────┘   └────┬─────┘                    │  │ (30-day retention)   │  │
│  │               │              │                          │  │ /aws/apigateway/...  │  │
│  │               └──────┬───────┘                          │  └─────────┬────────────┘  │
│  │                      │                                  |            │               │
│  │             ┌────────▼─────────┐                        │  ┌─────────▼────────────┐  │
│  │             │  HTTP_PROXY      │                        │  │ Datadog Lambda       │  │
│  │             │  Integration     │                        │  │ Forwarder            │  │
│  │             └────────┬─────────┘                        │  └─────────┬────────────┘  │
│  └──────────────────────┼──────────────────────────────────┘            │               │
│                         │                                               │               │
│                         │                                  ┌────────────▼─────────────┐ │
│                         │                                  │ Datadog Platform         │ │
│                         │                                  │ (Monitoring, Alerts,     │ │
│                         │                                  │  Dashboards)             │ │
│                         │                                  └──────────────────────────┘ │
└─────────────────────────┼───────────────────────────────────────────────────────────────┘
                          │ HTTPS (public)
                  ┌───────▼──────┐
                  │  Internet    │
                  └───────┬──────┘
                          │
┌─────────────────────────▼────────────────────────────────────────────────────┐
│               AWS Account: ctl-databricks (Lambdas to be migrated)           │
│  ┌────────────────────────────────────────────────────────────────────────┐  │
│  │         Lambda Function (public URL, auth_type=NONE)                   │  │
│  │                                                                        │  │
│  │  ┌──────────────────┬──────────────────┐                               │  │
│  │  │  $LATEST         │  alias: dev      │                               │  │
│  │  │  (base version)  │  (development)   │                               │  │
│  │  └────────┬─────────┴────────┬─────────┘                               │  │
│  │           │                  │                                         │  │
│  │  URLs:    │                  │                                         │  │
│  │  ├─ https://{id}.lambda-url.../$LATEST                                 │  │
│  │  └─ https://{id}.lambda-url.../dev                                     │  │
│  │           │                  │                                         │  │
│  │  ┌────────▼──────────────────▼─────────────────────────────────────┐   │  │
│  │  │  Conversation Simulator Lambda                                  │   │  │
│  │  │  - Handles application-level auth (Bearer/Basic tokens)         │   │  │
│  │  │  - Routes: /api/v1/texter_simulator, /api/v2/...                │   │  │
│  │  └────────────────────────┬────────────────────────────────────────┘   │  │
│  └───────────────────────────┼────────────────────────────────────────────┘  │
│                              │                                               │
│  ┌───────────────────────────▼───────────────────────────────────────┐       │
│  │              Databricks Serving Endpoints                         │       │
│  │  ┌─────────────────────────┐                                      │       │
│  │  │  ctl-dev workspace      │   (preprod API Gateway               │       │
│  │  │  - dev model endpoints  │    only accesses dev workspace)      │       │
│  │  │  - test data            │                                      │       │
│  │  └─────────────────────────┘                                      │       │
│  └───────────────────────────────────────────────────────────────────┘       │
└──────────────────────────────────────────────────────────────────────────────┘

Consumer Teams (VLM, Chimera) - Using Preprod Account
      │
      └──► Dev:     https://{api-id}.execute-api.us-east-1.amazonaws.com/dev/api/v1/texter_simulator
                        └──> Lambda alias: dev ──> ctl-dev Databricks workspace

Note: Prod API Gateway will be deployed in a separate prod AWS account (see Environment Isolation Architecture below)
```

---

## Environment Isolation Architecture

### Design Principle

Each AWS account's API Gateway should **only have access to Lambdas within the same environment boundary**:

| AWS Account | API Gateway Stages | Lambda Access | Databricks Workspace |
|-------------|-------------------|---------------|----------------------|
| **preprod** | dev, staging | Dev/Staging Lambdas only | ctl-dev |
| **prod** | prod | Prod Lambda only | ctl-prod |

### Target Architecture: Preprod Account

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              AWS Account: preprod                           │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │                        API Gateway: convosim-api                     │   │
│  │                                                                      │   │
│  │   ┌──────────────────┐        ┌──────────────────┐                   │   │
│  │   │   Stage: dev     │        │  Stage: staging  │                   │   │
│  │   └────────┬─────────┘        └────────┬─────────┘                   │   │
│  │            │                           │                             │   │
│  │            │        integraton TBD     │                             │   │
│  │            ▼                           ▼                             │   │
│  │   ┌──────────────────┐        ┌──────────────────┐                   │   │
│  │   │  Lambda: dev     │        │ Lambda: staging  │   (staging TBD)   │   │
│  │   └────────┬─────────┘        └────────┬─────────┘                   │   │
│  └────────────┼───────────────────────────┼─────────────────────────────┘   │
│               │                           │                                 │
│               └───────────┬───────────────┘                                 │
│                           │                                                 │
│   ✅ Can access: dev Lambda, staging Lambda                                 │
│   ❌ Cannot access: prod Lambda (different AWS account)                     │
│                                                                             │
└───────────────────────────┼─────────────────────────────────────────────────┘
                            │ HTTPS
                            ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                     Databricks Serving Endpoints                        │
│                      ┌───────────────────────┐                          │
│                      │  ctl-dev Databricks   │                          │
│                      │  workspace            │                          │
│                      │  - dev model endpoints│                          │
│                      │  - test data          │                          │
│                      └───────────────────────┘                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### Target Architecture: Prod Account

```
┌────────────────────────────────────────────────────────────────────────────┐
│                               AWS Account: prod                            │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                        API Gateway: convosim-api                    │   │
│  │                      ┌──────────────────┐                           │   │
│  │                      │   Stage: prod    │                           │   │
│  │                      └────────┬─────────┘                           │   │
│  │                               │                                     │   │
│  │                               │    Integration TBD                  │   │
│  │                               ▼                                     │   │
│  │                      ┌──────────────────┐                           │   │
│  │                      │  Lambda: prod    │                           │   │
│  │                      └────────┬─────────┘                           │   │
│  └───────────────────────────────┼─────────────────────────────────────┘   │
│                                  │                                         │
│   ✅ Can access: prod Lambda                                               │
│   ❌ Cannot access: dev Lambda, staging Lambda (different AWS account)     │
│                                                                            │
└──────────────────────────────────┼─────────────────────────────────────────┘
                                   │ HTTPS
                                   ▼
┌──────────────────────────────────────────────────────────────────────┐
│                      Databricks Serving Endpoints                    │
│                      ┌───────────────────────┐                       │
│                      │  ctl-prod Databricks  │                       │
│                      │  workspace            │                       │
│                      │  - prod model endpoints                       │
│                      │  - production data    │                       │
│                      └───────────────────────┘                       │
└──────────────────────────────────────────────────────────────────────┘
```

### Implementation Status

> **Preprod Lambda Deployed** ✅
>
> The preprod Lambda has been deployed to the preprod AWS account as part of [DATA-1674](https://crisistextline.atlassian.net/browse/DATA-1674).
> - Lambda function: `preprod-convosim-api-router`
> - Terraform: `terraform/accounts/preprod/shared-infrastructure/convosim_lambda.tf`
>
> **Prod Lambda Migration Pending**
>
> Prod account Lambda deployment is still pending.
> Once deployed, prod account will have its own Lambda connecting to ctl-prod Databricks workspace.

> **Integration Approach Pending**
>
> How API Gateway will integrate with Lambda in the same account is still to be defined:
>
> | Option | Description | Pros | Cons |
> |--------|-------------|------|------|
> | **Direct IAM Integration** | API Gateway invokes Lambda directly via `AWS_PROXY` | Most secure, lower latency, no Function URL needed | Tighter coupling |
> | **Private Function URL** | Lambda Function URL with `auth_type=AWS_IAM` | Decoupled, URL can change independently | Complex (requires SigV4 signing) |

---

## API Gateway URL Format

### Base URL Structure
```
https://{api-id}.execute-api.{region}.amazonaws.com/{stage}/{path}
```

| Component | Value | Stability | Notes |
|-----------|-------|-----------|-------|
| `{api-id}` | Random alphanumeric (e.g., `abc123xyz`) | **Stable** | Unique per API Gateway, never changes unless API is destroyed/recreated |
| `{region}` | `us-east-1` | **Stable** | AWS region where API Gateway is deployed |
| `{stage}` | `dev`, `staging` (preprod) or `prod` (prod account) | **Stable** | Stage name per account, never changes |
| `{path}` | `/api/v1/texter_simulator` | **Variable** | Application-level paths handled by Lambda |

### Real-World Examples

**Dev Stage:**
```bash
# Base URL
https://abc123xyz.execute-api.us-east-1.amazonaws.com/dev

# Full endpoint examples
POST https://abc123xyz.execute-api.us-east-1.amazonaws.com/dev/api/v1/texter_simulator
POST https://abc123xyz.execute-api.us-east-1.amazonaws.com/dev/api/v2/texter_simulator
POST https://abc123xyz.execute-api.us-east-1.amazonaws.com/dev/api/v1/summary/invocation
GET  https://abc123xyz.execute-api.us-east-1.amazonaws.com/dev/api/v1/texter_simulator_training
```

## Architecture Decisions

### 1. CORS Configuration

**Decision:** Rely on Lambda Function URL's built-in CORS configuration

**Lambda Function URL CORS (configured in Terraform):**
- `Access-Control-Allow-Origin: *`
- `Access-Control-Allow-Methods: POST, GET`
- `Access-Control-Allow-Credentials: true`
- `Access-Control-Allow-Headers: *`

**API Gateway Implementation:**
Since we use `HTTP_PROXY` integration, CORS headers from the Lambda Function URL pass through automatically. We only configure CORS at **one layer**:

1. **Gateway Responses** (4xx/5xx errors that occur at API Gateway level, before reaching Lambda)

**Why not use Method/Integration Responses for CORS?**
Using `integration_response` with `HTTP_PROXY` forces API Gateway to **buffer the entire response** before forwarding, adding significant latency. Since Lambda Function URL already returns CORS headers, they pass through the proxy automatically without buffering.

**Example:**
```bash
# Preflight request (browser sends OPTIONS)
curl -X OPTIONS \
  "https://{api-id}.execute-api.us-east-1.amazonaws.com/dev/api/v1/texter_simulator" \
  -H "Origin: https://vlm-app.example.com" \
  -H "Access-Control-Request-Method: POST"

# Response includes CORS headers (from Lambda Function URL)
HTTP/1.1 200 OK
Access-Control-Allow-Origin: *
Access-Control-Allow-Methods: POST, GET
Access-Control-Allow-Credentials: true
```
---

### 2. Pass-Through Authentication

**Decision:** API Gateway authorization = `NONE`, Lambda handles authentication

**Rationale:**
- **Existing Implementation:** Lambda already validates Bearer/Basic tokens
- **Minimal Migration:** No changes required to Lambda code or consumers
- **Application-Level Auth:** Auth logic stays with application (Lambda), not network layer (API Gateway)

**How it Works:**
```bash
# Consumer sends request with Authorization header
curl -X POST \
  "https://{api-id}.execute-api.us-east-1.amazonaws.com/dev/api/v1/texter_simulator" \
  -H "Authorization: Bearer abc123token" \
  -H "Content-Type: application/json" \
  -d '{"message": "Hello"}'

# API Gateway forwards ALL headers (including Authorization) to Lambda
# Lambda validates token and returns 200 OK or 401 Unauthorized
```

---

### 3. Security Concerns: Calling Cross-Account Public Lambda

**Current Setup:**
- Lambda Function URL in `ctl-databricks` account is **public** (auth_type=NONE)
- Anyone with the URL can invoke the Lambda (if they have valid app-level auth tokens)

**Security Risks:**
| Risk | Severity | Mitigation |
|------|----------|------------|
| **URL Exposure** | Medium | Lambda URL is not publicly documented; only API Gateway URL is shared with consumers |
| **DDoS/Abuse** | Medium | Lambda has concurrency limits; CloudWatch alarms monitor invocations |
| **Unauthenticated Calls** | Low | Lambda validates all requests; invalid tokens return 401 |
| **Cross-Account Access** | Low | No AWS-level trust required; uses standard HTTPS like any public endpoint |

**Why This is Acceptable:**
1. **Application-Level Auth:** Lambda requires valid tokens; unauthorized requests are rejected
2. **Internal Consumers:** Only VLM and Chimera teams (internal) have valid tokens
3. **Monitoring:** CloudWatch logs capture all requests for audit and alerting
4. **Cost:** Lambda invocation cost is minimal; abuse would be detected via billing alerts

---

### 4. CloudWatch Logging and Retention

**Decision:** Enable access logs for all stages, 30-day retention

**Implementation:**
- **Log Group per Stage:** `/aws/apigateway/convosim-api/{stage}` (e.g., `/aws/apigateway/convosim-api/dev`)
- **Retention:** 30 days (configurable)
- **Format:** JSON with request details (IP, method, path, status, response time)
- **IAM Role:** Account-wide CloudWatch role (see [API Gateway CloudWatch IAM Role](./api-gateway-cloudwatch-iam-role.md))

**Log Format:**
```json
{
  "requestId": "abc123-def456",
  "ip": "203.0.113.45",
  "caller": null,
  "user": null,
  "requestTime": "13/Jan/2026:10:30:15 +0000",
  "httpMethod": "POST",
  "resourcePath": "/api/v1/texter_simulator",
  "status": "200",
  "protocol": "HTTP/1.1",
  "responseLength": "1024"
}
```

**Datadog Integration (PENDING):**
- CloudWatch logs are automatically forwarded to Datadog via **Datadog Lambda Forwarder**
- Forwarder is a Lambda function that subscribes to CloudWatch log groups
- Enables centralized monitoring, alerting, and dashboards in Datadog platform

---

### 5. OPTIONS Method Proxied to Lambda

**Decision:** OPTIONS requests are proxied to Lambda, not handled by API Gateway

**How it Works:**
```
Browser                   API Gateway              Lambda
   |                           |                      |
   |--OPTIONS /api/v1/...----->|                      |
   |                           |----OPTIONS---------->|
   |                           |                      | (Lambda handles CORS)
   |                           |<---200 OK + CORS-----|
   |<--200 OK + CORS-----------|                      |
```

**Pros:**
- ✅ Lambda maintains full control over CORS behavior
- ✅ No duplication of CORS configuration between API Gateway and Lambda
- ✅ Consistent CORS headers regardless of request path
- ✅ Lambda can implement dynamic CORS logic (e.g., origin validation)

**Cons:**
- ❌ Extra Lambda invocation cost for every preflight request
- ❌ Additional latency (~50-100ms) compared to API Gateway handling OPTIONS
- ❌ Lambda must implement OPTIONS handler for all routes

---

### 6. Integration Timeout Settings

**Decision:** 29 seconds (29,000 milliseconds)

**Rationale:**
- **API Gateway Maximum:** REST API integration timeout is capped at 29 seconds
- **Lambda Default Timeout:** Most Lambda functions timeout at 30 seconds (Lambda max)
- **Model Inference:** Databricks model endpoints can take 5-20 seconds for inference

**Behavior:**
- If Lambda responds in < 29s → API Gateway returns response to client
- If Lambda takes > 29s → API Gateway returns **504 Gateway Timeout** (even if Lambda succeeds later)

**For Longer Operations:**
- Use asynchronous pattern: return job ID, poll for results
- Consider Step Functions for orchestration

---

### 7. REST API vs HTTP API

**Decision:** Use REST API (not HTTP API)

**Comparison:**

| Feature | REST API | HTTP API | Our Need |
|---------|----------|----------|----------|
| **API Keys** | ✅ Supported | ❌ Not supported | **Required** (Phase 2) |
| **Usage Plans** | ✅ Supported | ❌ Not supported | **Required** (Rate limiting per consumer) |
| **Request Validation** | ✅ Supported | ⚠️ Limited | Nice to have |
| **AWS WAF Integration** | ✅ Supported | ❌ Not supported | Nice to have |
| **Cost** | $3.50/million requests | $1.00/million requests | Acceptable ($2.50 extra) |
| **Latency** | ~70-80ms | ~50-60ms | Acceptable difference |

**Why REST API:**
- **API keys:** per consumer team (VLM, Chimera)
- **Usage Plans:** Rate limiting per consumer (e.g., 1000 requests/min for VLM, 500 for Chimera)
- **Future-Proof:** Supports AWS WAF for DDoS protection and IP filtering
- **Migration Cost:** Switching from HTTP to REST later would require URL changes for consumers

**Cost Estimate (1M requests/month):**
- REST API: $3.50
- CloudWatch Logs: ~$1.00
- Data Transfer: ~$1-3
- **Total:** ~$6/month

---

### 8. Multi-Stage Support and Management

**Decision:** Use stage variables to support multiple environments within each AWS account

> **Note:** This section describes the preprod account configuration. Prod account will have a separate API Gateway with only a prod stage. See [Environment Isolation Architecture](#environment-isolation-architecture) for details.

**Architecture (Preprod Account):**
```
Preprod API Gateway (one API ID)
├── /dev stage     → Lambda: dev     → ctl-dev Databricks
└── /staging stage → Lambda: staging → ctl-dev Databricks  (staging Lambda TBD)
```

**How Stage Variables Work (Current - Function URL):**
- Each API Gateway stage defines a `lambda_url` stage variable
- Integration URI references the stage variable: `${stageVariables.lambda_url}/{proxy}`
- At runtime, the correct Lambda alias URL is resolved based on the stage

**Stage-to-Alias Mapping (Preprod):**
```
/dev stage     → https://{lambda-id}.lambda-url.us-east-1.on.aws/dev/
/staging stage → https://{lambda-id}.lambda-url.us-east-1.on.aws/staging/  (TBD)
```

**Benefits:**
- ✅ One API Gateway per account serves its environments (cost-efficient)
- ✅ Same API ID for all stages within account (URL stability)
- ✅ Independent Lambda backends per stage
- ✅ Each stage gets its own CloudWatch log group
- ✅ Environment isolation via AWS account boundaries

**Trade-offs:**
- ⚠️ **Neutral:** All stages within same account share CORS, timeout, and integration settings

---

### 9. Deployment Lifecycle

#### Deployment Triggers

**Decision:** Use SHA1 hash triggers to force new deployment when configuration changes

**What Triggers a New Deployment:**
- ✅ Proxy resource changes (e.g., path_part modified)
- ✅ Method changes (e.g., authorization type changed)
- ✅ Integration changes (e.g., timeout or URI modified)

**What Does NOT Trigger Deployment:**
- ❌ Stage variable changes (e.g., updating Lambda alias URL)
- ❌ CloudWatch log settings changes
- ❌ Tags or description updates

#### Zero-Downtime Deployments

**Decision:** Create-before-destroy lifecycle

**How it Works:**
```
1. Detect configuration change (SHA1 hash changed)
2. Create NEW deployment (deployment-v2)
3. Switch stage to point at deployment-v2 (atomic operation)
4. Delete OLD deployment (deployment-v1)
```

**Downtime:** Zero - stage switch is atomic and takes <1 second

#### Does the API Gateway URL Change?

**Answer:** **No** - URL remains stable for normal changes

**URL Stability:**

| Scenario | URL Changes? | Example |
|----------|--------------|---------|
| **Normal config changes** (timeout, integration URI) | ❌ No | Update timeout: URL stays the same |
| **Stage variable changes** (Lambda alias URL) | ❌ No | Update Lambda URL: URL stays the same |
| **Add/remove stages** | ❌ No | Add `staging` stage: existing URLs unchanged |
| **Stage name change** | ✅ **Yes** | Rename `dev` → `development`: URL changes |
| **API name change** | ✅ **Yes** | Forces API recreation, new API ID |
| **Destroy and recreate API** | ✅ **Yes** | New API ID generated |

**Consumer Impact:**
- ✅ Consumers can safely hardcode the base URL
- ✅ Normal deployments require no consumer changes
- ⚠️ Only stage renames or API recreation require consumer updates

#### Triggering Spacelift Deployment

**Spacelift Stack:** `hermes-preprod-shared-infrastructure`

**Project Root:** `terraform/accounts/preprod/shared-infrastructure`

**How Spacelift Detects Changes:**
- Spacelift monitors the `project_root` directory for changes
- Module changes in `terraform/modules/` may NOT automatically trigger a plan (depends on `additional_project_globs` configuration)

**Steps to Force a Deployment:**

1. **If changing only modules** (e.g., `terraform/modules/api-gateway/`):
   - Make a small change in `terraform/accounts/preprod/shared-infrastructure/` (e.g., update a comment)
   - This ensures Spacelift detects the change and runs a plan

2. **If forcing API Gateway redeployment:**
   - Add/update a version string in the deployment triggers:
   ```hcl
   triggers = {
     redeployment = sha1(jsonencode([
       aws_api_gateway_resource.proxy.id,
       aws_api_gateway_method.proxy_any.id,
       aws_api_gateway_integration.proxy.id,
       "v2-description-of-change",  # Bump this to force redeployment
     ]))
   }
   ```

3. **Merge to main:**
   - Spacelift triggers automatically on push to `main` branch
   - `autodeploy = false` means you must manually confirm the apply in Spacelift UI

4. **Confirm in Spacelift:**
   - Go to [Spacelift](https://crisistextline.app.spacelift.io)
   - Find the `hermes-preprod-shared-infrastructure` stack
   - Review the plan and click "Confirm" to apply

---

## Open Questions and ToDos

### 1. Private API Gateway Endpoint

**Current:** API Gateway endpoint is **public** (REGIONAL)

**Option:** Make endpoint **PRIVATE** (requires VPC configuration)

**Jira:** TBD

---

### 2. API Gateway MOCK Integration for OPTIONS

**Current:** OPTIONS requests are proxied to Lambda

**Alternative:** API Gateway could handle OPTIONS with MOCK integration (no Lambda invocation)

**Benefits:**
- ✅ Eliminates Lambda invocation cost for preflight requests
- ✅ Reduces latency (~10-20ms vs ~50-100ms)
- ✅ API Gateway directly returns CORS headers

---

### 3. API Gateway Authorizer

**Current:** Authorization = NONE, Lambda handles auth

**Future Improvement:**
- Implement API Gateway Lambda Authorizer
- Move token validation to API Gateway layer

**Benefits:**
- ✅ Reject invalid tokens before reaching Lambda (saves Lambda invocations)
- ✅ Cache authorization decisions (reduce token validation overhead)
- ✅ Centralized auth logic (reusable across multiple Lambdas)

---

### 4. API Keys per Consumer

**Current:** No API keys, open to anyone with valid tokens

**Planned:** API keys per consumer team (VLM, Chimera) with rate limiting

**Benefits:**
- ✅ Rate limiting per consumer (e.g., VLM: 1000 req/min, Chimera: 500 req/min)
- ✅ Usage tracking per consumer
- ✅ Ability to revoke access per consumer

**Consumer Request Example:**
```bash
curl -X POST "https://{api-id}.execute-api.us-east-1.amazonaws.com/dev/api/v1/texter_simulator" \
  -H "x-api-key: VLM-API-KEY-12345" \
  -H "Authorization: Bearer token123"
```

**Jira:** [DATA-1637](https://crisistextline.atlassian.net/browse/DATA-1637)

---

### 5. AWS WAF Integration

**Current:** No WAF protection

**Question:** Do we need WAF for DDoS protection, IP filtering, or rate limiting?

**Use Cases:**
- **DDoS Protection:** Block malicious traffic patterns
- **IP Whitelisting:** Only allow requests from known IP ranges
- **Rate Limiting:** Global rate limit (e.g., 10,000 req/min across all consumers)
- **Bot Detection:** Block automated scraping attempts

**Trade-offs:**
- ✅ **Good:** Enhanced security and protection
- ❌ **Bad:** Additional cost (~$5/month base + $0.60/million requests)
- ❌ **Bad:** Additional operational overhead (rule management)

---

### 6. Encrypt CloudWatch Logs with KMS

**Current:** CloudWatch logs use default AWS encryption

**Question:** Do we need customer-managed KMS keys for log encryption?

**Benefits:**
- ✅ Full control over encryption keys
- ✅ Meet compliance requirements (HIPAA, PCI-DSS)
- ✅ Audit key usage via CloudTrail

**Trade-offs:**
- ❌ **Bad:** Additional cost (~$1/month per key + $0.03/10,000 requests)
- ❌ **Bad:** KMS key rotation and management overhead
- ⚠️ **Neutral:** AWS-managed encryption is sufficient for most use cases

---

### 7. Restrict Authorization Type for Methods

**Current:** All methods (including OPTIONS) have `authorization = "NONE"`

**Question:** Should we restrict authorization except for OPTIONS (CORS preflight)?

**Datadog Compliance Rule:**
> API Gateway methods should restrict the authorization type to prevent unauthenticated access, except for the OPTIONS method used in CORS preflight requests.

**Current Behavior:**
- `ANY /{proxy+}` method has `authorization = "NONE"`
- OPTIONS requests are proxied to Lambda (Lambda handles CORS)
- Lambda validates tokens for all non-OPTIONS requests

**Recommendation:**
- **Phase 0:** Keep current setup (Lambda handles auth)
- **Phase 1:** Implement Lambda Authorizer

---

### 8. Restrict CORS Allowed Origins

**Current:** CORS allows requests from any origin (`Access-Control-Allow-Origin: *`)

**Question:** Should we define specific origins (e.g., Vercel app) to only allow requests from known websites?

**Context:**
- Current implementation matches existing Lambda CORS behavior
- Assumes users are sending requests from browsers (preflight checks)

**Benefits:**
- ✅ Prevents unauthorized websites from making requests
- ✅ Reduces attack surface for CSRF-style attacks
- ✅ Better control over which frontends can access the API

**Trade-offs:**
- ⚠️ Requires maintaining a list of allowed origins
- ⚠️ Must update API Gateway when new frontends are added
- ⚠️ Only affects browser-based requests (not server-to-server calls)
