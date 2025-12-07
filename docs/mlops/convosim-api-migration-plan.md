# ConvoSim API Migration Plan

## Overview

This document outlines the phased migration plan to move the ConvoSim (Texter Simulator) API infrastructure from the wakanda-data-pipeline repository to the hermes repository, adding API Gateway for better API management, and creating proper dev/staging/prod environments.

**Author**: Data Engineering Team
**Created**: 2024-12-07
**Status**: Draft - Pending Team Review

---

## Table of Contents

1. [Current Architecture](#current-architecture)
2. [Target Architecture](#target-architecture)
3. [Migration Phases](#migration-phases)
4. [Phase 0: Stable Entry Point](#phase-0-stable-entry-point)
5. [Phase 1: Lift & Shift Lambda](#phase-1-lift--shift-lambda)
6. [Phase 2: Add Environments](#phase-2-add-environments)
7. [Phase 3: ECS for Production (Optional)](#phase-3-ecs-for-production-optional)
8. [Risk Mitigation](#risk-mitigation)
9. [Rollback Strategy](#rollback-strategy)
10. [Open Questions](#open-questions)

---

## Current Architecture

### System Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  CURRENT STATE                                                              │
│                                                                             │
│  ┌──────────────┐                                                          │
│  │ Guided Sims  │──┐                                                       │
│  │ (upstream)   │  │                                                       │
│  └──────────────┘  │     ┌─────────────────────────────────────────────┐  │
│                    │     │  Lambda Function URL                        │  │
│  ┌──────────────┐  ├────▶│  https://...lambda-url.us-east-1.on.aws/   │  │
│  │ Other Apps   │──┤     │                                             │  │
│  │ (upstream)   │  │     │  Account: ctl-databricks (135624721198)    │  │
│  └──────────────┘  │     │  Managed by: wakanda-data-pipeline repo     │  │
│                    │     └──────────────────┬──────────────────────────┘  │
│                    │                        │                              │
│                    │                        ▼                              │
│                    │     ┌─────────────────────────────────────────────┐  │
│                    │     │  Lambda: api_router                         │  │
│                    │     │  - Jailbreak detection                      │  │
│                    │     │  - Prompt engineering (system prompts)      │  │
│                    │     │  - AI disclosure filtering                  │  │
│                    │     │  - Response post-processing                 │  │
│                    │     └──────────────────┬──────────────────────────┘  │
│                    │                        │                              │
│                    │                        ▼                              │
│                    │     ┌─────────────────────────────────────────────┐  │
│                    │     │  Databricks Serving Endpoints               │  │
│                    │     │  Workspace: ctl-datascience                 │  │
│                    │     │  - texter_simulator_llm (prod)              │  │
│                    │     │  - texter_simulator_staging                 │  │
│                    │     │  - summary, conversation_monitoring, etc.   │  │
│                    │     └─────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Current Components

| Component | Location | Account |
|-----------|----------|---------|
| Lambda Function | `ctl-dev-serving_endpoint-api_router` | ctl-databricks (135624721198) |
| Lambda Function URL | `https://apalhnuxazy7q2vrh2cj3dudtu0miifi.lambda-url.us-east-1.on.aws/` | ctl-databricks |
| Lambda Code | `wakanda-data-pipeline/utils/aws_utils/python/src/endpoint_api/` | N/A |
| Lambda Terraform | `wakanda-data-pipeline/provisioning/workspaces/ctl-dev/ai-api-middleware/` | N/A |
| Databricks Endpoints | ctl-datascience workspace | ctl-databricks |
| Secrets (API keys) | `ctl-dev-us-east-1/api/v1/router/router_api_key` | ctl-databricks |
| SSM Parameters | `/ctl-dev-us-east-1/api/v2/texter_simulator/*` | ctl-databricks |

### Current Limitations

1. **No API Gateway** - Using Lambda Function URL directly
2. **Single environment** - No separation between dev/staging/prod
3. **No API key management** - Single shared API key for all consumers
4. **No rate limiting** - All consumers share same limits
5. **Tight coupling** - Infrastructure managed in wakanda repo, hard to separate concerns

---

## Target Architecture

### Final State (After All Phases)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  TARGET STATE                                                               │
│                                                                             │
│  ┌──────────────┐                                                          │
│  │ Guided Sims  │──┐     ┌─────────────────────────────────────────────┐  │
│  │ (upstream)   │  │     │  API Gateway (HTTP API)                     │  │
│  └──────────────┘  │     │  https://api.convosim.crisistextline.org    │  │
│                    ├────▶│                                             │  │
│  ┌──────────────┐  │     │  Account: preprod                           │  │
│  │ Other Apps   │──┤     │  Managed by: hermes repo + Spacelift       │  │
│  │ (upstream)   │  │     │                                             │  │
│  └──────────────┘  │     │  Features:                                  │  │
│                    │     │  - API Keys per consumer                    │  │
│                    │     │  - Rate limiting per consumer               │  │
│                    │     │  - Stages: /dev, /staging, /prod           │  │
│                    │     │  - Request/response logging                 │  │
│                    │     │  - Custom domain                            │  │
│                    │     └───────┬───────────┬───────────┬─────────────┘  │
│                    │             │           │           │                 │
│                    │         /dev        /staging     /prod               │
│                    │             │           │           │                 │
│                    │             ▼           ▼           ▼                 │
│                    │     ┌───────────┐ ┌───────────┐ ┌───────────┐        │
│                    │     │  Lambda   │ │  Lambda   │ │   ECS     │        │
│                    │     │  (dev)    │ │ (staging) │ │  (prod)   │        │
│                    │     └─────┬─────┘ └─────┬─────┘ └─────┬─────┘        │
│                    │           │             │             │               │
│                    │           ▼             ▼             ▼               │
│                    │     ┌─────────────────────────────────────────────┐  │
│                    │     │  Databricks Serving Endpoints               │  │
│                    │     │  - texter_simulator_llm (dev)               │  │
│                    │     │  - texter_simulator_staging                 │  │
│                    │     │  - texter_simulator_llm (prod)              │  │
│                    │     └─────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Benefits of Target Architecture

| Benefit | Description |
|---------|-------------|
| **API Management** | Centralized API Gateway with keys, rate limiting, logging |
| **Environment Separation** | Proper dev/staging/prod with isolated infrastructure |
| **Consumer Isolation** | Each consumer team gets own API key and usage limits |
| **Zero-Downtime Deployments** | Blue-green deployments via Lambda aliases or ECS |
| **Centralized Management** | All infrastructure in hermes, deployed via Spacelift |
| **Stable URLs** | Custom domain abstracts underlying infrastructure changes |

---

## Migration Phases

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 0          PHASE 1          PHASE 2          PHASE 3               │
│  ────────         ────────         ────────         ────────               │
│                                                                             │
│  Add API GW       Move Lambda      Add Stages       ECS for Prod           │
│  (proxy to        to hermes        (dev/stg/prod)   (optional)             │
│   existing)                                                                 │
│                                                                             │
│  ┌─────────┐     ┌─────────┐      ┌─────────┐      ┌─────────┐            │
│  │ 1-2 days│ ──▶ │ 3-5 days│ ──▶  │ 3-5 days│ ──▶  │ 5-7 days│            │
│  └─────────┘     └─────────┘      └─────────┘      └─────────┘            │
│                                                                             │
│  Zero risk       Moderate risk    Low risk         Low risk                │
│  (proxy only)    (code move)      (additive)       (additive)              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Phase 0: Stable Entry Point

**Duration**: 1-2 days
**Risk Level**: Very Low
**Objective**: Create a stable URL for upstream apps before making any backend changes

### Goals

1. Create API Gateway in hermes/preprod account
2. Proxy requests to existing Lambda Function URL
3. Provide stable URL for upstream apps to migrate to
4. Optional: Set up custom domain

### Architecture (Phase 0)

```
                                    hermes/preprod account
                                    ┌─────────────────────────────────┐
Consumer ───HTTPS──────────────────▶│  API Gateway (HTTP API)        │
                                    │  - Proxy integration            │
                                    │  - Route: ANY /{proxy+}        │
                                    └───────────────┬─────────────────┘
                                                    │
                                                    │ HTTP Proxy
                                                    ▼
                                    ctl-databricks account
                                    ┌─────────────────────────────────┐
                                    │  Existing Lambda Function URL   │
                                    │  (unchanged)                    │
                                    └─────────────────────────────────┘
```

### Terraform Files

```
hermes/terraform/accounts/preprod/convosim-api/
├── main.tf           # Provider configuration
├── api-gateway.tf    # HTTP API with proxy integration
├── custom-domain.tf  # Optional: custom domain setup
├── outputs.tf        # API Gateway URL output
├── variables.tf      # Configuration variables
└── backend.tf        # S3 backend configuration
```

### Tasks

- [ ] Create Terraform structure in hermes
- [ ] Create HTTP API Gateway with proxy integration
- [ ] Configure CORS settings (match existing Lambda settings)
- [ ] Create Spacelift stack for deployment
- [ ] Test API Gateway endpoint with sample requests
- [ ] Document new URL for upstream teams
- [ ] (Optional) Set up custom domain with ACM certificate
- [ ] Notify upstream teams of new stable URL
- [ ] Set deprecation timeline for old Lambda Function URL

### Success Criteria

- [ ] API Gateway deployed and accessible
- [ ] All existing endpoints work through API Gateway
- [ ] Response format identical to direct Lambda access
- [ ] Latency increase < 50ms

---

## Phase 1: Lift & Shift Lambda

**Duration**: 3-5 days
**Risk Level**: Moderate
**Objective**: Move Lambda code and infrastructure from wakanda to hermes

### Goals

1. Copy Lambda Python code to hermes repository
2. Create Lambda Terraform in hermes
3. Deploy Lambda via Spacelift
4. Update API Gateway to point to new Lambda
5. Deprecate old Lambda in ctl-databricks

### Architecture (Phase 1)

```
                                    hermes/preprod account
                                    ┌─────────────────────────────────┐
Consumer ───HTTPS──────────────────▶│  API Gateway (HTTP API)        │
                                    └───────────────┬─────────────────┘
                                                    │
                                                    │ Lambda Integration
                                                    ▼
                                    ┌─────────────────────────────────┐
                                    │  NEW Lambda (hermes-managed)    │
                                    │  - Same code as wakanda         │
                                    │  - Deployed via Spacelift       │
                                    └───────────────┬─────────────────┘
                                                    │
                                                    ▼
                                    ctl-databricks account
                                    ┌─────────────────────────────────┐
                                    │  Databricks Serving Endpoints   │
                                    │  (unchanged)                    │
                                    └─────────────────────────────────┘
```

### File Structure

```
hermes/terraform/accounts/preprod/convosim-api/
├── main.tf
├── api-gateway.tf        # Updated: Lambda integration
├── lambda.tf             # NEW: Lambda function definition
├── iam.tf                # NEW: Lambda execution role
├── secrets.tf            # NEW: Databricks tokens, API keys
├── ssm-parameters.tf     # NEW: Endpoint URLs, token ARNs
├── cloudwatch.tf         # NEW: Log groups, alarms
├── outputs.tf
├── variables.tf
├── backend.tf
└── lambda/
    └── src/
        ├── router.py
        ├── requirements.txt
        ├── bl_texter_simulator/
        │   ├── __init__.py
        │   ├── main.py
        │   ├── business_logic.py
        │   ├── config.py
        │   ├── input_processing.py
        │   ├── prompt_generation.py
        │   ├── response_generation.py
        │   └── response_processing.py
        ├── bl_summaries/
        │   ├── __init__.py
        │   └── main.py
        └── bl_training_final_assessment/
            ├── __init__.py
            └── main.py
```

### Tasks

- [ ] Copy Lambda Python code from wakanda to hermes
- [ ] Create Lambda Terraform configuration
- [ ] Create IAM role with required permissions
- [ ] Migrate secrets to preprod Secrets Manager
- [ ] Migrate SSM parameters to preprod
- [ ] Create Spacelift stack for Lambda deployment
- [ ] Set up CI/CD for Lambda code changes
- [ ] Update API Gateway to use Lambda integration
- [ ] Run integration tests against new Lambda
- [ ] Compare responses between old and new Lambda
- [ ] Create runbook for Lambda operations
- [ ] Deprecate old Lambda in ctl-databricks (after validation)

### API Contract Preservation

**Critical**: The API contract MUST remain unchanged.

| Endpoint | Method | Request Format | Response Format |
|----------|--------|----------------|-----------------|
| `/api/v2/texter_simulator` | POST | `{"body": {...}}` | `{"predictions": [{"generated_text": "..."}]}` |
| `/api/v1/summary/invocation` | POST | `{"body": {...}}` | `{"predictions": [...]}` |
| `/api/v1/texter_simulator_training` | POST | `{"body": {...}}` | `{"predictions": [...]}` |

### Success Criteria

- [ ] New Lambda deployed in preprod account
- [ ] API Gateway routes to new Lambda
- [ ] All endpoints return identical responses
- [ ] No changes required by upstream apps
- [ ] Old Lambda can be safely deprecated

---

## Phase 2: Add Environments

**Duration**: 3-5 days
**Risk Level**: Low
**Objective**: Create separate dev/staging/prod environments

### Goals

1. Create API Gateway stages (dev, staging, prod)
2. Create Lambda per stage (or use aliases)
3. Configure stage-specific Databricks endpoints
4. Add API keys per consumer per stage
5. Add rate limiting per stage

### Architecture (Phase 2)

```
                                    hermes/preprod account
                                    ┌─────────────────────────────────────────┐
                                    │  API Gateway (HTTP API)                 │
Consumer ───HTTPS──────────────────▶│                                         │
                                    │  ┌─────────┐ ┌─────────┐ ┌─────────┐   │
                                    │  │  /dev   │ │/staging │ │  /prod  │   │
                                    │  └────┬────┘ └────┬────┘ └────┬────┘   │
                                    └───────│──────────│──────────│──────────┘
                                            │          │          │
                                            ▼          ▼          ▼
                                    ┌───────────┐ ┌───────────┐ ┌───────────┐
                                    │ Lambda    │ │ Lambda    │ │ Lambda    │
                                    │ (dev)     │ │ (staging) │ │ (prod)    │
                                    └─────┬─────┘ └─────┬─────┘ └─────┬─────┘
                                          │             │             │
                                          ▼             ▼             ▼
                                    ┌─────────────────────────────────────────┐
                                    │  Databricks Serving Endpoints           │
                                    │  ┌───────────┐ ┌───────────┐ ┌────────┐│
                                    │  │    dev    │ │  staging  │ │  prod  ││
                                    │  └───────────┘ └───────────┘ └────────┘│
                                    └─────────────────────────────────────────┘
```

### URL Structure

```
Base URL: https://api.convosim.crisistextline.org

Dev:     /dev/api/v2/texter_simulator
Staging: /staging/api/v2/texter_simulator
Prod:    /prod/api/v2/texter_simulator

OR (subdomain approach):

Dev:     https://dev.api.convosim.crisistextline.org/api/v2/texter_simulator
Staging: https://staging.api.convosim.crisistextline.org/api/v2/texter_simulator
Prod:    https://api.convosim.crisistextline.org/api/v2/texter_simulator
```

### Databricks Endpoints (Existing)

| Environment | Endpoint Name | Status |
|-------------|---------------|--------|
| Dev | `texter_simulator_llm_v2` | Exists (NOT_READY - needs activation) |
| Staging | `texter_simulator_staging` | Exists (READY) |
| Prod | `texter_simulator_llm` | Exists (READY) |

### Tasks

- [ ] Verify/create Databricks endpoints for each environment
- [ ] Add API Gateway stages (dev, staging, prod)
- [ ] Create Lambda function per stage
- [ ] Configure stage-specific environment variables
- [ ] Create stage-specific secrets in Secrets Manager
- [ ] Implement API key management
- [ ] Add usage plans with rate limiting
- [ ] Set up stage-specific CloudWatch dashboards
- [ ] Document environment URLs for consumers
- [ ] Create consumer onboarding runbook

### API Key Management

| Consumer | Dev Key | Staging Key | Prod Key |
|----------|---------|-------------|----------|
| Guided Simulations | `gs-dev-xxx` | `gs-stg-xxx` | `gs-prod-xxx` |
| Training App | `ta-dev-xxx` | `ta-stg-xxx` | `ta-prod-xxx` |
| (Future consumers) | ... | ... | ... |

### Rate Limiting

| Environment | Rate Limit | Burst Limit |
|-------------|------------|-------------|
| Dev | 100 req/sec | 200 |
| Staging | 100 req/sec | 200 |
| Prod | 500 req/sec | 1000 |

### Success Criteria

- [ ] All three stages deployed and functional
- [ ] API keys issued per consumer per stage
- [ ] Rate limiting configured per stage
- [ ] Stage isolation verified (dev changes don't affect prod)
- [ ] Consumer documentation updated

---

## Phase 3: ECS for Production (Optional)

**Duration**: 5-7 days
**Risk Level**: Low
**Objective**: Replace production Lambda with ECS for better performance

### When to Do This Phase

Consider this phase if:
- Lambda cold starts are causing issues (> 1-2 seconds)
- Production traffic justifies always-on compute costs
- Need more control over runtime environment

Skip this phase if:
- Lambda performance is acceptable
- Cost optimization is priority
- Team prefers Lambda simplicity

### Architecture (Phase 3)

```
                                    hermes/preprod account
                                    ┌─────────────────────────────────────────┐
                                    │  API Gateway                            │
Consumer ───HTTPS──────────────────▶│                                         │
                                    │  ┌─────────┐ ┌─────────┐ ┌─────────┐   │
                                    │  │  /dev   │ │/staging │ │  /prod  │   │
                                    │  │ Lambda  │ │ Lambda  │ │   ECS   │   │
                                    │  └────┬────┘ └────┬────┘ └────┬────┘   │
                                    └───────│──────────│──────────│──────────┘
                                            │          │          │
                                            ▼          ▼          │
                                    ┌───────────┐ ┌───────────┐   │
                                    │ Lambda    │ │ Lambda    │   │
                                    │ (dev)     │ │ (staging) │   │
                                    └───────────┘ └───────────┘   │
                                                                  │
                                           ┌──────────────────────┘
                                           │
                                           ▼
                                    ┌─────────────────────────────────────────┐
                                    │  VPC Link → ALB → ECS Fargate          │
                                    │  - Always warm (no cold starts)         │
                                    │  - Auto-scaling based on load           │
                                    │  - Blue-green deployments               │
                                    └─────────────────────────────────────────┘
```

### Tasks

- [ ] Create Dockerfile for Lambda code
- [ ] Create ECR repository
- [ ] Create ECS task definition
- [ ] Create ECS Fargate service
- [ ] Create ALB with health checks
- [ ] Create VPC Link for API Gateway
- [ ] Update API Gateway prod route to use VPC Link
- [ ] Set up auto-scaling policies
- [ ] Configure blue-green deployment pipeline
- [ ] Run load tests comparing Lambda vs ECS
- [ ] Create operational runbook for ECS

### Success Criteria

- [ ] ECS service running in production
- [ ] Cold start latency eliminated
- [ ] Auto-scaling working correctly
- [ ] Blue-green deployments validated
- [ ] Cost analysis completed

---

## Risk Mitigation

### Phase 0 Risks

| Risk | Mitigation |
|------|------------|
| API Gateway adds latency | Monitor latency, expect < 50ms increase |
| CORS issues | Match existing Lambda CORS configuration exactly |
| Authentication bypass | Verify API key/auth flows work through proxy |

### Phase 1 Risks

| Risk | Mitigation |
|------|------------|
| Code differences after copy | Automated tests comparing old vs new responses |
| Missing dependencies | Create comprehensive requirements.txt |
| Secret/parameter misconfig | Validate all secrets/params before cutover |
| Response format changes | Contract tests validating exact response format |

### Phase 2 Risks

| Risk | Mitigation |
|------|------------|
| Wrong stage routing | Comprehensive testing of all stage endpoints |
| API key leakage | Secure key distribution, rotation policy |
| Rate limit too aggressive | Start with generous limits, tighten gradually |

### Phase 3 Risks

| Risk | Mitigation |
|------|------------|
| Container startup issues | Health checks, proper graceful shutdown |
| Network configuration | Test VPC Link connectivity thoroughly |
| Cost overruns | Monitor costs, set billing alarms |

---

## Rollback Strategy

### Phase 0 Rollback

```
1. Delete API Gateway
2. Direct consumers back to original Lambda Function URL
3. No data or state to preserve
```

### Phase 1 Rollback

```
1. Update API Gateway to proxy back to old Lambda
2. Consumers continue using API Gateway URL (no change for them)
3. Delete new Lambda in preprod
4. Investigate and fix issues
```

### Phase 2 Rollback

```
1. If stage-specific issue: route that stage to working Lambda
2. If systemic issue: rollback to Phase 1 state (single Lambda)
3. Preserve API keys and usage data
```

### Phase 3 Rollback

```
1. Update API Gateway prod route back to Lambda
2. ECS service can remain for debugging
3. No impact to dev/staging (still on Lambda)
```

---

## Open Questions

1. **Which AWS account for the API Gateway?**
   - Option A: preprod (alongside chimera-dev)
   - Option B: ctl-databricks (keep everything together)
   - Option C: New dedicated "ai-services" account

2. **Custom domain setup?**
   - Who manages the DNS zone?
   - What domain: `api.convosim.crisistextline.org` or other?
   - Do we need separate domains per environment?

3. **Databricks dev endpoint?**
   - `texter_simulator_llm_v2` is NOT_READY - do we need to activate it?
   - Or create a new dev endpoint?

4. **Consumer migration timeline?**
   - How long do we maintain old Lambda Function URL?
   - What's the deprecation notice period?

5. **API key distribution?**
   - How do we securely distribute API keys to consumers?
   - Secrets Manager cross-account access or other method?

6. **Monitoring and alerting?**
   - What metrics/alarms are critical?
   - Who gets paged for API issues?

---

## Timeline Summary

| Phase | Duration | Dependencies | Owner |
|-------|----------|--------------|-------|
| Phase 0 | 1-2 days | None | Data Eng |
| Phase 1 | 3-5 days | Phase 0 complete | Data Eng |
| Phase 2 | 3-5 days | Phase 1 complete | Data Eng |
| Phase 3 | 5-7 days | Phase 2 complete, cold start issues confirmed | Data Eng |

**Total estimated duration**: 2-3 weeks (excluding Phase 3)

---

## Next Steps

1. [ ] Review this plan with team
2. [ ] Answer open questions
3. [ ] Get stakeholder approval
4. [ ] Create JIRA epics/tickets for each phase
5. [ ] Begin Phase 0 implementation

---

## References

- [Current Lambda Code](https://github.com/CrisisTextLine/wakanda-data-pipeline/tree/main/utils/aws_utils/python/src/endpoint_api)
- [Current Lambda Terraform](https://github.com/CrisisTextLine/wakanda-data-pipeline/tree/main/provisioning/workspaces/ctl-dev/ai-api-middleware)
- [Databricks Serving Endpoints](https://dbc-6dca8e8f-4084.cloud.databricks.com)
- [AWS API Gateway HTTP API Docs](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api.html)
