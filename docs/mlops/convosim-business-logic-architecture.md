# ConvoSim Business Logic Architecture

## Overview

This document describes the architecture of the **Endpoint API Router** Lambda, a reverse proxy that provides secure, abstracted access to Databricks serving endpoints. The Lambda hosts multiple business logic modules that handle request transformation, guardrails, and response processing before/after invoking ML models served by Databricks.

**Key Capabilities:**
- Routes requests to appropriate business logic based on URL path
- Retrieves Databricks endpoint credentials dynamically from AWS SSM/Secrets Manager
- Applies pre/post-processing logic (guardrails, transformations) specific to each endpoint

> **Note:** Authentication and routing validation are handled upstream by API Gateway. See [Conversation Simulator API Gateway Architecture](./conversation-simulator-api-gateway-architecture.md) for details on API keys, CORS, custom domains, and explicit route definitions.

## End-to-End Flow Diagram (ConvoSim)

This diagram shows the complete request flow for the ConvoSim (texter_simulator) endpoint.

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              CONVOSIM APP                                       │
│                         (Frontend Application)                                  │
└─────────────────────────────────┬───────────────────────────────────────────────┘
                                  │
                                  │ POST /api/v2/texter_simulator
                                  │ x-api-key: <api_gateway_key>
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                    API GATEWAY (REST API, AWS_PROXY)                            │
│          https://api.ai-services-dev.crisistextline.org                         │
│                                                                                 │
│  - Validates route + method (explicit route definitions)                        │
│  - Enforces API key auth (x-api-key header)                                    │
│  - Handles CORS preflight (OPTIONS → MOCK integration)                         │
│  - Rejects undefined paths with 403 before reaching Lambda                     │
└─────────────────────────────────┬───────────────────────────────────────────────┘
                                  │ AWS_PROXY (direct Lambda invoke)
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         AWS LAMBDA                                              │
│                   Handler: router_v2.main                                       │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 1. ROUTING (core_router.py)                                             │   │
│  │    - /api/v2/texter_simulator → bl_texter_simulator                     │   │
│  │    - Retrieves endpoint credentials from SSM + Secrets Manager          │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                  │                                              │
│                                  ▼                                              │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 2. BUSINESS LOGIC (bl_texter_simulator)                                 │   │
│  │                                                                          │   │
│  │    a) Parse request & build model input:                                 │   │
│  │       - conversation_id, prompt, issue (scenario)                        │   │
│  │       - language, temperature, max_tokens                                │   │
│  │                                                                          │   │
│  │    b) Initialize conversation:                                           │   │
│  │       - Select crisis scenario (bullying, grief, overdose, etc.)         │   │
│  │       - Generate system prompt with persona details                      │   │
│  │                                                                          │   │
│  │    c) Apply INPUT guardrails:                                            │   │
│  │       - Jailbreak detection                                              │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                  │                                              │
└──────────────────────────────────┼──────────────────────────────────────────────┘
                                   │
                                   │ POST /serving-endpoints/.../invocations
                                   │ Authorization: Bearer <databricks_obo_token>
                                   │ Body: { messages, max_tokens, temperature }
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                      DATABRICKS SERVING ENDPOINT                                │
│                        texter_simulator_llm_v2                                  │
│  URL: https://<workspace>.cloud.databricks.com/serving-endpoints/...           │
└─────────────────────────────────┬───────────────────────────────────────────────┘
                                  │
                                  │ Response: { choices: [{ message: { content } }] }
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         AWS LAMBDA (continued)                                  │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 3. RESPONSE PROCESSING (response_processing.py)                          │   │
│  │                                                                          │   │
│  │    a) Apply OUTPUT guardrails (with retry loop):                         │   │
│  │       - Remove AI phrases ("I am an AI") - max 2 retries                 │   │
│  │       - Remove refusal phrases ("I cannot") - max 5 retries              │   │
│  │       - Remove repetitive sentences - max 2 retries                      │   │
│  │                                                                          │   │
│  │    b) Truncate at last punctuation mark                                  │   │
│  │                                                                          │   │
│  │    c) Split into 1-3 messages (randomized):                              │   │
│  │       - 1 message: 30% chance                                            │   │
│  │       - 2 messages: 25% chance                                           │   │
│  │       - 3 messages: 45% chance                                           │   │
│  │                                                                          │   │
│  │    d) Format response: { predictions: [{ generated_text }] }             │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                                                                 │
└─────────────────────────────────┬───────────────────────────────────────────────┘
                                  │
                                  │ HTTP 200
                                  │ { predictions: [{ generated_text: "..." }] }
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              CONVOSIM APP                                       │
│                    Displays simulated texter response                           │
└─────────────────────────────────────────────────────────────────────────────────┘
```

## Component Details

### Router (`router_v2.py` + `core_router.py`)

The Lambda entry point is `router_v2.main`, which handles REST API proxy event format (from API Gateway `AWS_PROXY` integration). It delegates to `core_router.py` for dispatch.

**`router_v2.py` responsibilities:**
- Extracts `path` and `httpMethod` from the API Gateway event
- Handles base64 body decoding (`isBase64Encoded`)
- Strips the stage prefix (e.g., `/dev`) that API Gateway prepends
- Injects CORS headers into all responses via `_with_cors()` helper

**`core_router.py` responsibilities:**
- Maintains the shared route table (`ROUTES` dict)
- Resolves SSM parameter paths based on style (`v1` or `v2`)
- Retrieves endpoint credentials (URL + OBO token) from SSM + Secrets Manager
- Dispatches to the appropriate business logic handler

**Route Table:**

| Path | Business Logic Module | Databricks Endpoint |
|------|----------------------|---------------------|
| `POST /api/v1/texter_simulator` | (dummy response) | - |
| `POST /api/v2/texter_simulator` | `bl_texter_simulator` | `texter_simulator_llm_v2` |
| `POST /api/v1/summary/invocation` | `bl_summaries` | `databricks-claude-haiku-4-5` |
| `POST /api/v1/texter_simulator_training` | `bl_training_final_assessment` | `texter_simulator_llm_v2` |
| `POST /api/v1/message_monitoring` | `bl_message_monitoring` | `message_monitoring_llm` |
| `POST /api/v1/conversation_monitoring` | `bl_conversation_monitoring` | *(none - uses conversation metadata)* |

### Business Logic Modules

Each module follows a standard pattern with a `function_handler` entry point:

```python
def function_handler(*, app_request, endpoint_url, endpoint_bearer_token) -> dict:
    # 1. Parse and validate incoming request
    # 2. Apply pre-processing (guardrails, transformations)
    # 3. Call Databricks serving endpoint
    # 4. Apply post-processing
    # 5. Return formatted response (statusCode, headers, body)
```

Endpoint credentials are resolved and injected by `core_router.py` before calling the handler. Modules that don't need credentials (e.g., `bl_conversation_monitoring`) receive only `app_request`.

#### `bl_texter_simulator`

**Purpose:** Business logic for the Texter Simulator endpoint used by ConvoSim.

| File | Purpose |
|------|---------|
| `main.py` | Entry point, delegates to `business_logic.py` |
| `business_logic.py` | Orchestrates the processing pipeline |
| `input_processing.py` | Request parsing, conversation init |
| `prompt_generation.py` | Prompt construction and formatting |
| `response_generation.py` | Calls Databricks endpoint |
| `response_processing.py` | Response parsing and guardrails |
| `config.py` | Configuration constants, scenarios, refusal messages |

**Processing Pipeline:**
```
┌─────────────────────────────────────────────────────────────────────────┐
│                        INPUT PROCESSING                                  │
│                                                                          │
│  parse_app_request() → contains_jailbreak() → initialize_system_prompt()│
│         ↓                        ↓                       ↓              │
│  Extract prompt,         Guardrail: detect       Add system message,    │
│  conversation_id,        manipulation attempts   select scenario,       │
│  model_input                                     language config        │
└─────────────────────────────────────────────────────────────────────────┘
                                   ↓
┌─────────────────────────────────────────────────────────────────────────┐
│                        OUTPUT GENERATION                                 │
│                                                                          │
│  generate_sim() → Databricks Serving Endpoint → process_model_response()│
│        ↓                      ↓                         ↓               │
│  Build request,         ML model inference,      Parse response,        │
│  add auth header        generate text            apply post-guardrails, │
│                                                  format for client      │
└─────────────────────────────────────────────────────────────────────────┘
```

#### `bl_summaries`

**Purpose:** Business logic for the summarization endpoint.

> **Note:** This module uses the `databricks-claude-haiku-4-5` serving endpoint (separate from texter_simulator).

#### `bl_training_final_assessment`

**Purpose:** Business logic for training final assessment used by the Chat UI.

> **Note:** This module shares the `texter_simulator_llm_v2` serving endpoint with `bl_texter_simulator`.

#### `bl_message_monitoring`

**Purpose:** Business logic for message-level monitoring metrics.

> **Note:** This module calls the `message_monitoring_llm` serving endpoint (hosted in a separate Databricks workspace in dev).

#### `bl_conversation_monitoring`

**Purpose:** Business logic for conversation-level monitoring metrics.

> **Note:** Unlike other business logic modules, this module does **not** call a Databricks model serving endpoint. Instead, it calculates business logic using conversation metadata extracted from message monitoring data.

## Configuration & Secrets

### SSM Parameters

Parameters are stored in AWS Systems Manager Parameter Store. The naming convention varies by environment:

**Preprod (v2 style):**
```
/databricks/{workspace}/serving-endpoint/{endpoint_name}/{parameter}
```

| Parameter Path | Description |
|----------------|-------------|
| `/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_url` | Databricks serving endpoint URL |
| `/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn` | Secrets Manager ARN for OBO token |
| `/databricks/{workspace}/serving-endpoint/summary/endpoint_url` | Summary endpoint URL |
| `/databricks/{workspace}/serving-endpoint/summary/endpoint_bearer_token_arn` | Secrets Manager ARN for summary OBO token |
| `/databricks/{workspace}/serving-endpoint/message_monitoring_llm/endpoint_url` | Message monitoring endpoint URL |
| `/databricks/{workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn` | Secrets Manager ARN for monitoring OBO token |

The SSM style (`v1` or `v2`) is selected by the router entry point — `router_v2.py` uses `v2`, legacy `router.py` uses `v1`. `core_router.py` resolves the correct paths via `_SSM_TEMPLATES`.

### Secrets Manager

| Secret | Purpose |
|--------|---------|
| **OBO Token (texter_simulator)** | Authenticates Lambda calls to ctl-dev Databricks endpoints (texter_simulator, summary, training) |
| **OBO Token (message_monitoring)** | Authenticates Lambda calls to ctl-datascience Databricks endpoint |

> **Note:** OBO (On-Behalf-Of) tokens are Databricks Personal Access Tokens generated for Service Principals. See [ml-team-serving-endpoint-access.md](./ml-team-serving-endpoint-access.md) for details on how these tokens are managed.

### Key Design Decisions

1. **Secrets via ARN Indirection**: SSM stores ARNs pointing to Secrets Manager, not actual secrets — allows rotation without Lambda redeployment
2. **Guardrails Layer**: Lambda provides input/output filtering that the raw Databricks endpoint cannot
3. **Response Splitting**: Simulates natural texting behavior by splitting responses into multiple messages
4. **Centralized Credential Retrieval**: `core_router.py` resolves and injects credentials before calling BL handlers, keeping modules decoupled from SSM/Secrets Manager

## Deployment

### Repository Structure

```
hermes/
├── lambdas/endpoint_api/                    # Lambda source code
│   ├── router_v2.py                         # Entry point (API Gateway REST API)
│   ├── core_router.py                       # Shared routing + credential resolution
│   ├── router.py                            # Legacy entry point (Function URL)
│   ├── bl_texter_simulator/                 # Texter simulator BL
│   ├── bl_summaries/                        # Summarization BL
│   ├── bl_training_final_assessment/        # Training assessment BL
│   ├── bl_message_monitoring/               # Message monitoring BL
│   ├── bl_conversation_monitoring/          # Conversation monitoring BL
│   ├── common_utils/                        # Shared utilities (AWS config, etc.)
│   └── pyproject.toml                       # Python dependencies
│
├── terraform/accounts/preprod/shared-infrastructure/
│   ├── convosim_lambda.tf                   # Lambda + IAM + SSM + Secrets
│   └── main.tf                              # API Gateway configuration
│
└── .github/workflows/
    ├── convosim-lambda-deploy.yml            # Reusable deployment workflow
    └── convosim-lambda-deploy-preprod.yml    # Preprod trigger
```

### Lambda Configuration

| Setting | Value |
|---------|-------|
| `lambda_handler` | `router_v2.main` |
| `lambda_runtime` | `python3.12` |
| `lambda_timeout` | `800` seconds |
| `lambda_memory_size` | `512` MB |
| `package_type` | `Zip` (code deployed via GitHub Actions) |
| `create_function_url` | `false` (traffic via API Gateway) |

### Deployment Pipeline

- **Infrastructure** (Terraform) is deployed via **Spacelift** on merge to main
- **Lambda code** is deployed via **GitHub Actions** on pushes that modify `lambdas/endpoint_api/`
- Preprod deploys on any non-main branch push; prod deploys on merge to main

### Logs

Lambda logs are available in CloudWatch:
- Log Group: `/aws/lambda/{workspace_name}-serving_endpoint-api_router`

## Related Documentation

- [Conversation Simulator API Gateway Architecture](./conversation-simulator-api-gateway-architecture.md) - API Gateway, auth, CORS, routing, custom domains
- [ml-team-serving-endpoint-access.md](./ml-team-serving-endpoint-access.md) - Service Principal OBO token management
