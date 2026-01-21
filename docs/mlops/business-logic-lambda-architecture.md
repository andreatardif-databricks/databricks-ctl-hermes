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

### Authentication Model

The Lambda URL itself is **publicly accessible** (no AWS IAM authentication), but the router implements custom API key authentication:

```
┌─────────────┐      ┌───────────────────┐      ┌────────────────────┐
│   Client    │      │   Lambda Router   │      │  Secrets Manager   │
└──────┬──────┘      └─────────┬─────────┘      └─────────┬──────────┘
       │                       │                          │
       │  POST /api/v2/...     │                          │
       │  Authorization:       │                          │
       │  Bearer <api_key>     │                          │
       │──────────────────────▶│                          │
       │                       │                          │
       │                       │  Get expected API key    │
       │                       │─────────────────────────▶│
       │                       │                          │
       │                       │  Return stored key       │
       │                       │◀─────────────────────────│
       │                       │                          │
       │                       │  Compare:                │
       │                       │  provided_key == stored? │
       │                       │                          │
       │  401 Unauthorized     │                          │
       │◀──────────────────────│  (if mismatch)           │
       │                       │                          │
       │  200 OK + response    │                          │
       │◀──────────────────────│  (if match)              │
       │                       │                          │
```

### Current Endpoints

| Environment | Lambda Function URL |
|-------------|---------------------|
| **ctl-dev** | `https://4bskpdal7scjxzo7oksqat3c3i0bajdo.lambda-url.us-east-1.on.aws` |
| **ctl-prod** | `https://y7em73v7xx3ct4dxahejfb73gu0armmf.lambda-url.us-east-1.on.aws` |

**Full endpoint example:**
```
https://4bskpdal7scjxzo7oksqat3c3i0bajdo.lambda-url.us-east-1.on.aws/api/v2/texter_simulator
└────────────────────────────────────────────────────────────────────┘└────────────────────────┘
                        Lambda Function URL                                  Route Path
```

## Architecture Diagram

```
                                    ┌─────────────────────────────────────────────────────────────────┐
                                    │                     AWS LAMBDA                                   │
                                    │                  (Endpoint API Router)                           │
                                    │                                                                  │
                                    │   ┌─────────────────────────────────────────────────────────┐   │
┌────────────────┐   HTTPS POST     │   │                    router.py                            │   │
│                │  (Bearer Auth)   │   │                                                         │   │
│  Client App    │─────────────────►│   │  1. Extract path and method from event                 │   │
│  (Chat UI,     │                  │   │  2. Authenticate request (API key from Secrets Mgr)    │   │
│   Platform)    │                  │   │  3. Route to appropriate business logic module         │   │
│                │◄─────────────────│   │                                                         │   │
└────────────────┘   JSON Response  │   │  Routes:                                               │   │
                                    │   │   /api/v2/texter_simulator → bl_texter_simulator       │   │
                                    │   │   /api/v1/summary/invocation → bl_summaries            │   │
                                    │   │   /api/v1/texter_simulator_training → bl_training...   │   │
                                    │   └──────────────────────────┬──────────────────────────────┘   │
                                    │                              │                                   │
                                    │   ┌──────────────────────────▼──────────────────────────────┐   │
                                    │   │            Business Logic Modules                        │   │
                                    │   │                                                          │   │
                                    │   │  ┌─────────────────┐ ┌───────────────┐ ┌──────────────┐│   │
                                    │   │  │bl_texter_simulator│ │ bl_summaries  │ │bl_training_..││   │
                                    │   │  │                 │ │               │ │              ││   │
                                    │   │  │ • Input parsing │ │ • Request     │ │• Assessment  ││   │
                                    │   │  │ • Jailbreak     │ │   formatting  │ │  logic       ││   │
                                    │   │  │   detection     │ │ • Response    │ │• Response    ││   │
                                    │   │  │ • Conversation  │ │   processing  │ │  formatting  ││   │
                                    │   │  │   init          │ │               │ │              ││   │
                                    │   │  │ • Disclosure    │ │               │ │              ││   │
                                    │   │  │   checks        │ │               │ │              ││   │
                                    │   │  └────────┬────────┘ └───────┬───────┘ └──────┬───────┘│   │
                                    │   └───────────┼──────────────────┼────────────────┼─────────┘   │
                                    └───────────────┼──────────────────┼────────────────┼─────────────┘
                                                    │                  │                │
                                                    │   HTTPS POST     │                │
                                                    │  (Bearer Token)  ▼                ▼
┌─────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                              DATABRICKS WORKSPACE                                                    │
│                                 (ctl-datascience)                                                   │
│                                                                                                      │
│   ┌─────────────────────────────────────────────────────────────────────────────────────────────┐   │
│   │                              SERVING ENDPOINTS (ML Models)                                   │   │
│   │                                                                                              │   │
│   │  ┌─────────────────────────────────────────────────────────────────────────────────────┐   │   │
│   │  │                    texter_simulator_llm_v2                                         │   │   │
│   │  │                    (Shared Model Serving Endpoint)                                 │   │   │
│   │  │                                                                                    │   │   │
│   │  │  Used by: texter_simulator, summary, texter_simulator_training                     │   │   │
│   │  └─────────────────────────────────────────────────────────────────────────────────────┘   │   │
│   │                                                                                              │   │
│   └──────────────────────────────────────────────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────────────────────────────────────────────┘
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

## Request Flow

```mermaid
sequenceDiagram
    participant Client as Client App
    participant Lambda as API Router Lambda
    participant SSM as AWS SSM Parameter Store
    participant ASM as AWS Secrets Manager
    participant BL as Business Logic Module
    participant DB as Databricks Serving Endpoint

    Client->>Lambda: POST /api/v2/texter_simulator<br/>(Authorization: Bearer <api_key>)
    
    Lambda->>ASM: Get API key for validation
    ASM-->>Lambda: API key
    Lambda->>Lambda: Validate request auth
    
    alt Invalid Auth
        Lambda-->>Client: 401 Unauthorized
    end
    
    Lambda->>Lambda: Route to bl_texter_simulator
    
    Lambda->>SSM: Get endpoint_url<br/>/{workspace}/api/v2/texter_simulator/endpoint_url
    SSM-->>Lambda: https://...databricks.com/.../invocations
    
    Lambda->>SSM: Get bearer_token_arn<br/>/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link
    SSM-->>Lambda: arn:aws:secretsmanager:...
    
    Lambda->>ASM: Get bearer token value
    ASM-->>Lambda: dapi... (OBO token)
    
    Lambda->>BL: process_app_request(request, url, token)
    
    BL->>BL: Input Processing<br/>(parse, validate, guardrails)
    
    BL->>DB: POST /serving-endpoints/.../invocations<br/>(Authorization: Bearer dapi...)
    DB-->>BL: Model response
    
    BL->>BL: Response Processing<br/>(format, guardrails)
    
    BL-->>Lambda: Processed response
    Lambda-->>Client: 200 OK (JSON response)
```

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

### Deployment Steps

> [!IMPORTANT]
> Dependencies must be installed locally before deployment, as Terragrunt packages the entire source directory for the Lambda.

#### Prerequisites
- AWS CLI configured with appropriate profile (e.g., `sso-databricks-workspace-admin`)
- Python 3.10+
- OpenTofu 1.10.6+ (via Homebrew)

#### 1. Install Python Dependencies

```bash
cd wakanda-data-pipeline/utils/aws_utils/python/src/endpoint_api
pip install --target . requests==2.25.1
```

#### 2. Deploy Infrastructure (First Time Only)

If deploying to a new environment, deploy secrets and parameters first:

```bash
# For ctl-dev:
cd wakanda-data-pipeline/provisioning/workspaces/ctl-dev/ai-api-middleware/secrets
terragrunt apply

cd ../parameters
terragrunt apply
```

#### 3. Deploy Lambda

```bash
# For ctl-dev:
cd wakanda-data-pipeline/provisioning/workspaces/ctl-dev/ai-api-middleware/lambda-endpoint-api

# Set AWS profile
export AWS_PROFILE=<your-databricks-developer-profile>
export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=<your-databricks-developer-profile>

# Initialize and deploy
terragrunt init
terragrunt plan
terragrunt apply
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

## End-to-End Deployment Flow for New Business Logic

This section describes the complete process for deploying a new business logic module to the Lambda. Use this as a checklist when onboarding new endpoints.

### Overview: What Gets Deployed

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│                           DEPLOYMENT COMPONENTS                                      │
│                                                                                      │
│  ┌──────────────────────┐   ┌──────────────────────┐   ┌──────────────────────────┐│
│  │  1. DATABRICKS       │   │  2. AWS CONFIG       │   │  3. LAMBDA CODE          ││
│  │     (ctl-datascience)│   │     (SSM/Secrets)    │   │     (wakanda repo)       ││
│  │                      │   │                      │   │                          ││
│  │  • Serving Endpoint  │──▶│  • SSM: endpoint_url │──▶│  • bl_* module           ││
│  │  • Service Principal │   │  • SSM: token_arn    │   │  • router.py route       ││
│  │  • OBO Token         │   │  • Secret: OBO token │   │  • requirements.txt      ││
│  └──────────────────────┘   └──────────────────────┘   └──────────────────────────┘│
│           ▲                          ▲                          ▲                   │
│           │                          │                          │                   │
│     Managed via              Managed via               Managed via                  │
│      Hermes TF          Wakanda Provisioning         Wakanda Code                   │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

### Step 1: Prerequisites (Databricks Setup)

Before adding code, ensure these exist in Databricks (`ctl-datascience` workspace):

| Component | Description | Where to Configure |
|-----------|-------------|-------------------|
| **Serving Endpoint** | The ML model endpoint (e.g., `conversation_monitoring`) | Databricks UI or Wakanda TF |
| **Service Principal** | Identity for Lambda to authenticate | Hermes: `terraform/accounts/ctl-databricks/ctl-datascience/` |
| **OBO Token** | Bearer token for API calls | Auto-generated by Hermes TF |
| **Endpoint Permissions** | `CAN_QUERY` on the serving endpoint | Hermes: `serving_endpoint_access` variable |

> See [ml-team-serving-endpoint-access.md](./ml-team-serving-endpoint-access.md) for details on Service Principal setup.

### Step 2: AWS Configuration (SSM Parameters & Secrets)

Each business logic module requires these AWS resources:

```
AWS SSM Parameter Store                    AWS Secrets Manager
┌─────────────────────────────────────┐   ┌────────────────────────────────────┐
│ /{workspace}/api/v1/{endpoint}/     │   │ /databricks/ctl-datascience/       │
│   endpoint_url                      │──▶│   {service_principal}/token        │
│   endpoint_bearer_token_link  ──────│───│                                    │
└─────────────────────────────────────┘   └────────────────────────────────────┘
```

**Example for `conversation_monitoring`:**

| Resource | Path/ARN | Value |
|----------|----------|-------|
| SSM Parameter | `/{workspace}/api/v1/conversation_monitoring/endpoint_url` | `https://dbc-xxx.cloud.databricks.com/serving-endpoints/conversation_monitoring/invocations` |
| SSM Parameter | `/{workspace}/api/v1/conversation_monitoring/endpoint_bearer_token_link` | `arn:aws:secretsmanager:us-east-1:xxx:secret:/databricks/ctl-datascience/guided_simulations/token` |
| Secret | (referenced by ARN above) | `dapi...` (OBO token) |

**Where to configure:** `wakanda/provisioning/workspaces/ctl-dev/ai-api-middleware/parameters/`

### Step 3: Create Business Logic Module

Create a new directory following the naming convention `bl_{endpoint_name}`:

```
utils/aws_utils/python/src/endpoint_api/
└── bl_new_endpoint/
    ├── main.py              # Entry point (function_handler)
    ├── business_logic.py    # Core processing logic
    ├── config.py            # Configuration constants
    ├── input_processing.py  # Request parsing/validation
    └── README.md            # Module documentation
```

**`main.py` Template:**

```python
import logging
import boto3
import json
from bl_new_endpoint.business_logic import process_app_request

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

def function_handler(*, event, workspace, aws_region):
    session = boto3.session.Session(region_name=aws_region)
    ssm_client = session.client('ssm')

    # 1. Retrieve endpoint URL from SSM
    endpoint_url = ssm_client.get_parameter(
        Name=f"/{workspace}/api/v1/new_endpoint/endpoint_url"
    )["Parameter"]["Value"]

    # 2. Retrieve bearer token ARN from SSM
    bearer_token_arn = ssm_client.get_parameter(
        Name=f"/{workspace}/api/v1/new_endpoint/endpoint_bearer_token_link"
    )["Parameter"]["Value"]

    # 3. Retrieve actual token from Secrets Manager
    asm_client = session.client('secretsmanager')
    endpoint_bearer_token = asm_client.get_secret_value(
        SecretId=bearer_token_arn
    )['SecretString']

    # 4. Parse and validate request
    if 'body' not in event:
        return {"statusCode": 400, "body": "Request body is missing"}
    
    app_request = json.loads(event['body'])

    # 5. Process request (calls Databricks endpoint internally)
    response = process_app_request(app_request, endpoint_url, endpoint_bearer_token)

    # 6. Return response
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(response)
    }
```

### Step 4: Add Route in Router

Update `router.py` to import and route to the new module:

```python
# Add import at top
import bl_new_endpoint.main as bl_new_endpoint

# Add route in the routing logic (inside main function)
elif (path.startswith(f"/{BASE_URI_PREFIX}/v1/new_endpoint") and method == "POST"):
    logger.info(f"Calling /{BASE_URI_PREFIX}/v1/new_endpoint")
    return bl_new_endpoint.function_handler(event=event, workspace=workspace, aws_region=aws_region)
```

### Step 5: Update Dependencies

If your module requires new Python packages, add them to `requirements.txt`:

```bash
# Example: Adding openai and langchain
requests==2.32.4
openai==1.109.1
langchain
langchain-core==0.3.63
pydantic==2.9.2
tiktoken
```

### Step 6: Deploy Lambda

```bash
# 1. Navigate to source directory
cd wakanda-data-pipeline/utils/aws_utils/python/src/endpoint_api

# 2. Install dependencies locally (CRITICAL - packages are bundled with Lambda)
pip install --target . -r requirements.txt

# 3. Navigate to deployment directory
cd ../../../../../../provisioning/workspaces/ctl-dev/ai-api-middleware/lambda-endpoint-api/

# 4. Set AWS profile
export AWS_PROFILE=<your-databricks-developer-profile>
export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=<your-databricks-developer-profile>

# 5. Deploy
terragrunt init
terragrunt plan   # Review changes
terragrunt apply  # Apply changes
```

### Step 7: Verify Deployment

**Test the endpoint:**
```bash
curl -X POST \
  'https://4bskpdal7scjxzo7oksqat3c3i0bajdo.lambda-url.us-east-1.on.aws/api/v1/new_endpoint' \
  -H 'Authorization: Bearer <your-api-key>' \
  -H 'Content-Type: application/json' \
  -d '{"your": "request_payload"}'
```

**Check CloudWatch logs:**
- Log Group: `/aws/lambda/ctl-dev-serving_endpoint-api_router`

---

## Current Routes

| Route | Business Logic Module | Databricks Endpoint |
|-------|----------------------|---------------------|
| `POST /api/v1/texter_simulator` | (dummy response) | - |
| `POST /api/v2/texter_simulator` | `bl_texter_simulator` | `texter_simulator_llm_v2` |
| `POST /api/v1/summary/invocation` | `bl_summaries` | `texter_simulator_llm_v2` |
| `POST /api/v1/texter_simulator_training` | `bl_training_final_assessment` | `texter_simulator_llm_v2` |
| `POST /api/v1/message_monitoring` | `bl_message_monitoring` | `message_monitoring` |
| `POST /api/v1/conversation_monitoring` | `bl_conversation_monitoring` | *(none - uses conversation metadata)* |

## Lambda Endpoints

| Environment | Lambda URL |
|-------------|------------|
| ctl-dev | `https://4bskpdal7scjxzo7oksqat3c3i0bajdo.lambda-url.us-east-1.on.aws` |
| ctl-prod | `https://y7em73v7xx3ct4dxahejfb73gu0armmf.lambda-url.us-east-1.on.aws` |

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
