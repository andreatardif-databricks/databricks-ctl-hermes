# Business Logic Lambda Architecture

## Overview

This document describes the architecture of the **Endpoint API Router** Lambda, a reverse proxy that provides secure, abstracted access to Databricks serving endpoints. The Lambda hosts multiple business logic modules that handle request transformation, guardrails, and response processing before/after invoking ML models served by Databricks.

**Key Capabilities:**
- Routes requests to appropriate business logic based on URL path
- Authenticates incoming requests using API keys stored in AWS Secrets Manager
- Retrieves Databricks endpoint credentials dynamically from AWS SSM/Secrets Manager
- Applies pre/post-processing logic (guardrails, transformations) specific to each endpoint

## Lambda Function URL

The Lambda is exposed to clients via **AWS Lambda Function URLs** - a built-in feature that provides a dedicated HTTPS endpoint without requiring API Gateway.

### How It Works

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│                           LAMBDA FUNCTION URL                                        │
│                                                                                      │
│   AWS automatically generates a unique HTTPS endpoint when you enable              │
│   Function URLs in the Lambda configuration:                                        │
│                                                                                      │
│   https://<unique-id>.lambda-url.<region>.on.aws                                    │
│   │        │              │                  │                                      │
│   │        │              │                  └─── AWS domain suffix                 │
│   │        │              └─── AWS region (us-east-1)                               │
│   │        └─── Randomly generated unique identifier                               │
│   └─── HTTPS (TLS 1.2, managed by AWS)                                             │
│                                                                                      │
│   Example:                                                                           │
│   https://4bskpdal7scjxzo7oksqat3c3i0bajdo.lambda-url.us-east-1.on.aws             │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

### Configuration

In Terragrunt (`terragrunt.hcl`), this setting enables the Function URL:

```hcl
inputs = {
  create_function_url = true   # Creates public HTTPS endpoint
}
```

### Request Format

When a client makes a request to the Lambda URL, AWS transforms it into an event object:

```
Client Request                              Lambda Event Object
─────────────────                           ───────────────────
POST /api/v2/texter_simulator          →    {
Authorization: Bearer abc123                  "rawPath": "/api/v2/texter_simulator",
Content-Type: application/json                "requestContext": {
                                                "http": {
{"prompt": "Hello"}                              "method": "POST"
                                                }
                                              },
                                              "headers": {
                                                "authorization": "Bearer abc123",
                                                "content-type": "application/json"
                                              },
                                              "body": "{\"prompt\": \"Hello\"}"
                                            }
```

## End-to-End Flow Diagram (ConvoSim)

This diagram shows the complete request flow for the ConvoSim (texter_simulator) endpoint, including all AWS resources and processing steps.

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              CONVOSIM APP                                       │
│                         (Frontend Application)                                  │
└─────────────────────────────────┬───────────────────────────────────────────────┘
                                  │
                                  │ POST /api/v2/texter_simulator
                                  │ Authorization: Bearer <router_api_key>
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         AWS LAMBDA                                              │
│            ctl-dev-us-east-1-serving_endpoint-api_router                        │
│  URL: https://<function-id>.lambda-url.us-east-1.on.aws/                        │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 1. AUTHENTICATION                                                        │   │
│  │    - Reads API key ARN from SSM Parameter Store                          │   │
│  │      (/{workspace}/api/v1/router/router_api_key_arn)                     │   │
│  │    - Retrieves actual API key from Secrets Manager                       │   │
│  │    - Validates Bearer token against stored key                           │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                  │                                              │
│                                  ▼                                              │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 2. ROUTING (router.py)                                                   │   │
│  │    - /api/v2/texter_simulator → bl_texter_simulator                      │   │
│  │    - /api/v1/summary/invocation → bl_summaries                           │   │
│  │    - /api/v1/texter_simulator_training → bl_training_final_assessment    │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                  │                                              │
│                                  ▼                                              │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 3. BUSINESS LOGIC (bl_texter_simulator/main.py)                          │   │
│  │                                                                          │   │
│  │    a) Retrieve configs from SSM Parameter Store:                         │   │
│  │       - /{workspace}/api/v2/texter_simulator/endpoint_url                │   │
│  │       - /{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link  │   │
│  │                                                                          │   │
│  │    b) Retrieve Databricks OBO token from Secrets Manager                 │   │
│  │                                                                          │   │
│  │    c) Parse request & build model input:                                 │   │
│  │       - conversation_id, prompt, issue (scenario)                        │   │
│  │       - language, temperature, max_tokens                                │   │
│  │                                                                          │   │
│  │    d) Initialize conversation:                                           │   │
│  │       - Select crisis scenario (bullying, grief, overdose, etc.)         │   │
│  │       - Generate system prompt with persona details                      │   │
│  │                                                                          │   │
│  │    e) Apply INPUT guardrails:                                            │   │
│  │       - Jailbreak detection                                              │   │
│  │       - Suicide screening modification                                   │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                  │                                              │
└──────────────────────────────────┼──────────────────────────────────────────────┘
                                   │
                                   │ POST /serving-endpoints/texter_simulator_llm_v2/invocations
                                   │ Authorization: Bearer <databricks_obo_token>
                                   │ Body: { messages, max_tokens, temperature }
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                      DATABRICKS SERVING ENDPOINT                                │
│                        texter_simulator_llm_v2                                  │
│  URL: https://<workspace>.cloud.databricks.com/serving-endpoints/...           │
│                                                                                 │
│  Model: <catalog>.<schema>.texter_simulator_llm (version 2)                     │
│  Throughput: Configurable (scale to zero enabled in dev)                        │
│                                                                                 │
└─────────────────────────────────┬───────────────────────────────────────────────┘
                                  │
                                  │ Response: { choices: [{ message: { content } }] }
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         AWS LAMBDA (continued)                                  │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ 4. RESPONSE PROCESSING (response_processing.py)                          │   │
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

### AWS Resources Summary

| Resource Type | Path/Name | Purpose |
|---------------|-----------|---------|
| **SSM Parameter** | `/{workspace}/api/v1/router/router_api_key_arn` | ARN of the router API key secret |
| **SSM Parameter** | `/{workspace}/api/v2/texter_simulator/endpoint_url` | Databricks serving endpoint URL |
| **SSM Parameter** | `/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link` | ARN of the Databricks OBO token secret |
| **Secret** | `{workspace}/api/v1/router/router_api_key` | API key for authenticating incoming requests |
| **Secret** | `{workspace}/api/v2/texter_simulator/service-principal-token` | Databricks OBO token for calling serving endpoint |

### Key Design Decisions

1. **Two-Token Architecture**: Separates app authentication (router API key) from Databricks authentication (OBO token)
2. **Secrets via ARN Indirection**: SSM stores ARNs, not actual secrets - allows rotation without Lambda redeployment
3. **Guardrails Layer**: Lambda provides input/output filtering that the raw Databricks endpoint cannot
4. **Response Splitting**: Simulates natural texting behavior by splitting responses into multiple messages

## Component Details

### Router (`router.py`)

The router is the Lambda entry point that handles authentication and routing.

**Key Responsibilities:**
1. **Request Authentication**: Validates incoming API key against the stored key in Secrets Manager
2. **Path Routing**: Maps URL paths to business logic modules
3. **Environment Configuration**: Injects workspace and region context

**Current Routes:**

| Path | Method | Business Logic Module | Description |
|------|--------|----------------------|-------------|
| `/api/v1/texter_simulator` | POST | (dummy response) | Legacy v1 endpoint |
| `/api/v2/texter_simulator` | POST | `bl_texter_simulator` | Conversation simulator |
| `/api/v1/summary/invocation` | POST | `bl_summaries` | Conversation summarization |
| `/api/v1/texter_simulator_training` | POST | `bl_training_final_assessment` | Training assessment |

### Business Logic Modules

Each module follows a standard pattern with a `function_handler` entry point:

```python
def function_handler(*, event, workspace, aws_region) -> dict:
    # 1. Retrieve endpoint URL and token from SSM/Secrets Manager
    # 2. Parse and validate incoming request
    # 3. Apply pre-processing (guardrails, transformations)
    # 4. Call Databricks serving endpoint
    # 5. Apply post-processing
    # 6. Return formatted response
```

#### `bl_texter_simulator`

**Purpose:** Business logic for the Texter Simulator endpoint used by Chat UI.

**Files:**
| File | Purpose |
|------|---------|
| `main.py` | Entry point, SSM/Secrets retrieval |
| `business_logic.py` | Orchestrates the processing pipeline |
| `input_processing.py` | Request parsing, conversation init, jailbreak detection |
| `prompt_generation.py` | Prompt construction and formatting |
| `response_generation.py` | Calls Databricks endpoint |
| `response_processing.py` | Response parsing and guardrails |
| `config.py` | Configuration constants and refusal messages |

**Processing Pipeline:**
```
┌─────────────────────────────────────────────────────────────────────────┐
│                        INPUT PROCESSING                                  │
│                                                                          │
│  parse_app_request() → initialize_conversation() → parse_prompt()       │
│         ↓                        ↓                       ↓              │
│  Extract prompt,         Add system message,      Split into           │
│  conversation_id,        language config          message objects      │
│  model_input                                                            │
│                                                                          │
│  contains_jailbreak() → check_and_modify_messages()                     │
│         ↓                        ↓                                      │
│  Guardrail: detect       Apply disclosure checks,                       │
│  manipulation attempts   language-specific filters                      │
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

> **Note:** This module shares the same Databricks serving endpoint (`texter_simulator_llm_v2`) as `bl_texter_simulator` and `bl_training_final_assessment`.

#### `bl_training_final_assessment`

**Purpose:** Business logic for training final assessment used by the Chat UI.

> **Note:** This module shares the same Databricks serving endpoint (`texter_simulator_llm_v2`) as `bl_texter_simulator` and `bl_summaries`.

#### `bl_conversation_monitoring`

**Purpose:** Business logic for conversation-level monitoring metrics.

> **Note:** Unlike other business logic modules, this module does **not** call a Databricks model serving endpoint. Instead, it calculates business logic using conversation metadata extracted from message monitoring data.

## Configuration & Secrets

### SSM Parameters

Parameters are stored in AWS Systems Manager Parameter Store with the following naming convention:

```
/{workspace}/api/{version}/{endpoint_name}/{parameter}
```

**Example Parameters:**
| Parameter Path | Description |
|----------------|-------------|
| `/{workspace}/api/v1/router/router_api_key_arn` | ARN of the API key secret for request auth |
| `/{workspace}/api/v2/texter_simulator/endpoint_url` | Databricks serving endpoint URL |
| `/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link` | ARN of the OBO token secret |

### Secrets Manager

| Secret Type | Purpose |
|-------------|---------|
| **Router API Key** | Authenticates incoming requests from client apps |
| **Databricks OBO Token** | Authenticates Lambda calls to Databricks endpoints |

> **Note:** OBO (On-Behalf-Of) tokens are Databricks Personal Access Tokens generated for Service Principals. See [ml-team-serving-endpoint-access.md](./ml-team-serving-endpoint-access.md) for details on how these tokens are managed.

## Deployment

### Repository Structure

```
wakanda-data-pipeline/
├── utils/aws_utils/python/src/endpoint_api/    # Lambda source code
│   ├── router.py                                # Main router logic
│   ├── bl_texter_simulator/                     # Texter simulator BL
│   ├── bl_summaries/                            # Summarization BL
│   ├── bl_training_final_assessment/            # Training assessment BL
│   └── requirements.txt                         # Python dependencies
│
└── provisioning/workspaces/
    ├── ctl-dev/ai-api-middleware/               # ctl-dev deployment
    │   ├── lambda-endpoint-api/terragrunt.hcl   # Lambda configuration
    │   ├── parameters/terragrunt.hcl            # SSM parameters
    │   └── secrets/terragrunt.hcl               # Secrets Manager secrets
    │
    └── ctl-prod/serving-endpoint/endpoint-api/  # ctl-prod deployment
        ├── lambda/terragrunt.hcl
        ├── parameters/terragrunt.hcl
        └── secrets/terragrunt.hcl
```

### Environment-Specific Paths

| Environment | AWS Account | Deployment Path |
|-------------|-------------|-----------------|
| ctl-dev | ctl-databricks | `provisioning/workspaces/ctl-dev/ai-api-middleware/lambda-endpoint-api/` |
| ctl-prod | ctl-databricks | `provisioning/workspaces/ctl-prod/serving-endpoint/endpoint-api/lambda/` |

### Lambda Configuration

Key settings from `terragrunt.hcl`:

| Setting | Value | Description |
|---------|-------|-------------|
| `lambda_handler` | `router.main` | Entry point function |
| `lambda_runtime` | `python3.8` | Python runtime version |
| `lambda_timeout` | `800` | Max execution time (seconds) |
| `create_function_url` | `true` | Creates public Lambda URL |

## Current Routes

| Route | Business Logic Module | Databricks Endpoint |
|-------|----------------------|---------------------|
| `POST /api/v1/texter_simulator` | (dummy response) | - |
| `POST /api/v2/texter_simulator` | `bl_texter_simulator` | `texter_simulator_llm_v2` |
| `POST /api/v1/summary/invocation` | `bl_summaries` | `texter_simulator_llm_v2` |
| `POST /api/v1/texter_simulator_training` | `bl_training_final_assessment` | `texter_simulator_llm_v2` |
| `POST /api/v1/message_monitoring` | `bl_message_monitoring` | `message_monitoring` |
| `POST /api/v1/conversation_monitoring` | `bl_conversation_monitoring` | *(none - uses conversation metadata)* |

## Troubleshooting

### Common Issues

| Issue | Solution |
|-------|----------|
| `terraform-provider-aws` timeout | Kill stuck processes: `pkill terraform-provider-aws` |
| State lock errors | `terragrunt force-unlock <lock-id>` |
| Cache corruption | `rm -rf .terragrunt-cache && terragrunt init` |
| Plugin timeout | `TF_PLUGIN_TIMEOUT=300 terragrunt plan` |
| SSM Parameter not found | Verify parameter exists at `/{workspace}/api/v1/{endpoint}/...` |
| 401 Unauthorized | Check router API key in Secrets Manager |
| 500 on Databricks call | Verify OBO token is valid and has `CAN_QUERY` permission |

### Logs

Lambda logs are available in CloudWatch:
- Log Group: `/aws/lambda/{workspace}-serving_endpoint-api_router`

## Related Documentation

- [ml-team-serving-endpoint-access.md](./ml-team-serving-endpoint-access.md) - Service Principal OBO token management
- [wakanda/openapi/README.md](https://github.com/CrisisTextLine/wakanda-data-pipeline/blob/main/openapi/README.md) - OpenAPI specification
- [wakanda/provisioning/README.md](https://github.com/CrisisTextLine/wakanda-data-pipeline/blob/main/provisioning/README.md) - Infrastructure overview
