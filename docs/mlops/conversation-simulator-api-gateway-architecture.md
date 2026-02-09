# Conversation Simulator API Gateway Architecture

## Context and Problem Statement

The Conversation Simulator Lambda Function URL changes every time there's a new deployment, requiring upstream teams (VLM, Chimera) to re-integrate with a new URL. We need a **stable URL** that remains constant regardless of backend changes, and supports future requirements like API keys and rate limiting per consumer.

## Architecture Overview (Current State)

> **Note:** This diagram shows the **current temporary architecture** where Lambdas live in `ctl-databricks` account.
> See [Environment Isolation Architecture](#environment-isolation-architecture) for the **target architecture**.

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
│  │  Stage: dev │ Integration: HTTP_PROXY → Lambda Function URL                     │    │
│  └──────────────────────────────────┬──────────────────────────────────────────────┘    │
└─────────────────────────────────────┼───────────────────────────────────────────────────┘
                                      │ HTTPS (public)
                                      ▼
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│               AWS Account: ctl-databricks (Lambdas to be migrated)                      │
│  ┌─────────────────────────────────────────────────────────────────────────────────┐    │
│  │  Conversation Simulator Lambda (public URL, auth_type=NONE)                     │    │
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

<<<<<<< HEAD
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
=======
### Pending Implementation

> **Lambda Migration Pending:** Currently, all Lambdas live in the `ctl-databricks` account. Migration tracked in [DATA-1636](https://crisistextline.atlassian.net/browse/DATA-1636).
>>>>>>> origin/main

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

### 2. CORS Configuration

**Decision:** Rely on Lambda Function URL's built-in CORS configuration

Since we use `HTTP_PROXY` integration, CORS headers from Lambda pass through automatically. API Gateway only configures CORS for Gateway Responses (4xx/5xx errors).

### 3. Pass-Through Authentication

**Decision:** API Gateway authorization = `NONE`, Lambda handles authentication

- Lambda already validates Bearer/Basic tokens
- No changes required to Lambda code or consumers

### 4. Integration Timeout

**Decision:** 29 seconds (API Gateway REST API maximum)

- Databricks model endpoints can take 5-20 seconds for inference
- For longer operations, use async pattern (return job ID, poll for results)

### 5. CloudWatch Logging

**Decision:** Enable access logs for all stages, 30-day retention

- Log Group: `/aws/apigateway/convosim-api/{stage}`
- IAM Role: Account-wide CloudWatch role (see [API Gateway CloudWatch IAM Role](./api-gateway-cloudwatch-iam-role.md))

### 6. Deployment Lifecycle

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
| CORS Origins | Allow all (`*`) | Restrict to known frontends |
