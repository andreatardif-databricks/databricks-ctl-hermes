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
│  │  API Gateway (REST API)                                                         │    │
│  │  Custom Domain: https://api.ai-services-dev.crisistextline.org                  │    │
│  │  Stage: dev │ Integration: AWS_PROXY → Lambda (invoke ARN)                      │    │
│  └──────────────────────────────────┬──────────────────────────────────────────────┘    │
│                                     │ AWS_PROXY (direct invocation, no public URL)      │
│                                     ▼                                                   │
│  ┌─────────────────────────────────────────────────────────────────────────────────┐    │
│  │  Conversation Simulator Lambda (no Function URL, no public endpoint)            │    │
│  │  - Handler: router_v2.main (API Gateway REST API event format)                  │    │
│  │  - Handles application-level auth (Bearer/Basic tokens)                         │    │
│  │  - Routes: /api/v1/texter_simulator, /api/v2/...                                │    │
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
| `aws_lambda_permission` resource | Allows API Gateway to invoke the Lambda function |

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

REST API chosen for future API keys and rate limiting per consumer.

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
- Adds timing-safe auth comparison (`hmac.compare_digest`)
- Module-level secret cache (5-minute TTL) to reduce Secrets Manager calls across warm invocations

**Handler:** `router_v2.main`
**Source:** `lambdas/endpoint_api/router_v2.py`

### 4. CORS Configuration

**Decision:** Lambda returns CORS headers directly in responses

With `AWS_PROXY` integration, API Gateway passes the Lambda response directly to the client. The Lambda Function URL CORS configuration is no longer used (Function URL is disabled). CORS headers must be included in the Lambda response. API Gateway only configures CORS for Gateway Responses (4xx/5xx errors).

### 5. Pass-Through Authentication

**Decision:** API Gateway authorization = `NONE`, Lambda handles authentication

- Lambda validates Bearer/Basic tokens with timing-safe comparison
- No changes required to consumers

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

---

## Open Questions

| Topic | Current State | Future Option |
|-------|---------------|---------------|
| Private API Gateway | Public (REGIONAL) | Make PRIVATE (requires VPC) |
| OPTIONS handling | Proxied to Lambda | MOCK integration (saves Lambda cost) |
| API Gateway Authorizer | Lambda handles auth | Lambda Authorizer (cache auth decisions) |
| API Keys | None | Per consumer team - [DATA-1637](https://crisistextline.atlassian.net/browse/DATA-1637) |
| AWS WAF | None | DDoS protection, IP filtering |
| CORS Origins | Lambda-controlled headers | Restrict to known frontends |
| Router v1 cleanup | `router.py` still exists alongside `router_v2.py` | Remove `router.py` once migration is confirmed |
