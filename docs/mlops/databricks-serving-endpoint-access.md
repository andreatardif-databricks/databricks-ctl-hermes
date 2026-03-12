# Serving Endpoint API Access Architecture

## Overview

This document describes the architecture for providing programmatic access to Databricks serving endpoints in the ctl-datascience workspace. The solution uses Databricks Service Principals with OBO (On-Behalf-Of) tokens for authentication, implemented in a scalable pattern that makes it easy to add new service principals.

## Current Configuration

### Service Principal: `guided_simulations`

The `guided_simulations` service principal has access to the following serving endpoints:

| Endpoint | URL |
|----------|-----|
| `conversation_monitoring` | https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/conversation_monitoring/invocations |
| `summary` | https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/summary/invocations |
| `texter_simulator` | https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator/invocations |
| `message_monitoring` | https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/message_monitoring/invocations |
| `texter_simulator_training` | https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator_training/invocations |
| `texter_simulator_staging` | https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator_staging/invocations |

**Token Location:** `/databricks/ctl-datascience/guided_simulations/token` in AWS Secrets Manager

## Authentication Method: Service Principal OBO Token

### What is an OBO Token?

An **OBO (On-Behalf-Of) Token** is a Databricks Personal Access Token (PAT) that is programmatically generated for a Service Principal. It allows applications to authenticate with Databricks APIs "on behalf of" the service principal.

**Token Format:**
```
dapi[32-35 hexadecimal characters]
Example: dapiXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
```

### How to Retrieve the Token

**AWS CLI:**
```bash
aws --profile <your-profile> secretsmanager get-secret-value \
  --secret-id "/databricks/ctl-datascience/guided_simulations/token" \
  --query 'SecretString' --output text
```

**AWS Console:**
1. Go to AWS Secrets Manager in the shared-infra account (135624721198)
2. Search for `/databricks/ctl-datascience/guided_simulations/token`
3. Click "Retrieve secret value"

### How OBO Tokens Provide Endpoint Access

```
┌─────────────────────────────────────────────────────────────────────┐
│                    DATABRICKS WORKSPACE                             │
│                   (ctl-datascience)                                 │
│                                                                     │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │ Service Principal: guided_simulations                         │  │
│  │                                                               │  │
│  │ Properties:                                                   │  │
│  │ • application_id: <uuid>                                      │  │
│  │ • Member of: databricks-ctl-datascience-us-east-1-can-use-pat │  │
│  │ • OBO Token Generated: dapi[...]                              │  │
│  └───────────────────────────────────────────────────────────────┘  │
│                           │                                         │
│                           │ has permissions                         │
│                           ▼                                         │
│  ┌────────────────────────────────────────────────────────────┐     │
│  │ Serving Endpoints (6 endpoints)                            │     │
│  │                                                            │     │
│  │ Each endpoint has permission:                              │     │
│  │ • service_principal_name: <application_id>                 │     │
│  │ • permission_level: CAN_QUERY                              │     │
│  └────────────────────────────────────────────────────────────┘     │
└─────────────────────────────────────────────────────────────────────┘
```

**Access Flow:**

1. **Service Principal Creation**: A service principal is created in the Databricks workspace
2. **PAT Group Membership**: Service principal is added to the `{workspace}-can-use-pat` group, which grants the ability to use Personal Access Tokens
3. **OBO Token Generation**: The Databricks API generates an OBO token for the service principal
4. **Endpoint Permissions**: The service principal is granted `CAN_QUERY` permission on each of the 6 serving endpoints
5. **Token Usage**: Applications use the OBO token as a Bearer token in API requests

### Security Model

The OBO token provides scoped access through multiple layers:

```
┌─────────────────────────────────────────────────────────────────────┐
│ Layer 1: Service Principal Identity                                 │
│ • Unique identity in Databricks workspace                           │
│ • Not tied to any individual user                                   │
│ • Managed through Infrastructure as Code (Hermes)                   │
└─────────────────────────────────────────────────────────────────────┘
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Layer 2: PAT Generation Capability                                  │
│ • Membership in can-use-pat group                                   │
│ • Required prerequisite for OBO token generation                    │
│ • Controlled at workspace level                                     │
└─────────────────────────────────────────────────────────────────────┘
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Layer 3: Resource-Level Permissions                                 │
│ • Explicit CAN_QUERY permission on each endpoint                    │
│ • Token can ONLY access resources with granted permissions          │
│ • Cannot access other workspace resources                           │
└─────────────────────────────────────────────────────────────────────┘
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Layer 4: Token Storage & Retrieval                                  │
│ • Token stored in AWS Secrets Manager                               │
│ • IAM policies control who can retrieve the token                   │
│ • Separate from Databricks permissions                              │
└─────────────────────────────────────────────────────────────────────┘
```

**Permission Levels for Serving Endpoints:**

| Permission | Capabilities |
|------------|--------------|
| `CAN_QUERY` | Invoke the endpoint via API calls (recommended for ML Team) |
| `CAN_MANAGE` | Modify endpoint configuration, update models, manage lifecycle |
| `CAN_VIEW` | View endpoint configuration and metadata (read-only) |

## Infrastructure Architecture

### High-Level Component Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                         HERMES REPOSITORY                           │
│                    (Infrastructure as Code)                         │
│                                                                     │
│  terraform/accounts/ctl-databricks/ctl-datascience/                 │
│  ├── main.tf              (Service Principals + Permissions)        │
│  ├── data.tf              (Databricks data sources)                 │
│  ├── providers.tf         (Databricks & AWS providers)              │
│  ├── variables.tf         (serving_endpoint_access map)             │
│  ├── outputs.tf           (Service principal details)               │
│  └── terraform.tfvars     (Configuration values)                    │
│                                                                     │
│  Modules Used:                                                      │
│  • terraform/modules/databricks/service-principal                   │
│  • terraform/modules/databricks/serving-endpoint                    │
│  • terraform/modules/aws-secret-manager                             │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              │ terraform apply
                              │
                              ▼
┌───────────────────────────────────────────────────────────────────────┐
│                    DATABRICKS WORKSPACE                               │
│                   ctl-datascience (1318538007099837)                  │
│                   dbc-6dca8e8f-4084.cloud.databricks.com              │
│                                                                       │
│  Resources Created:                                                   │
│  • Service Principal: guided_simulations                              │
│  • Group Membership: databricks-ctl-datascience-us-east-1-can-use-pat │
│  • OBO Token: dapi[32chars]                                           │
│  • Permissions: CAN_QUERY on 6 serving endpoints                      │
└───────────────────────────────────────────────────────────────────────┘
                              │
                              │ token stored
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    AWS SECRETS MANAGER                              │
│                    (shared-infra account: 135624721198)             │
│                                                                     │
│  Secret: /databricks/ctl-datascience/guided_simulations/token       │
│  Value: dapiXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX                        │
│  Type: SecureString                                                 │
│  Tags: { Purpose: "serving-endpoint-api-access" }                   │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              │ Applications retrieve
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    CLIENT APPLICATIONS                              │
│                                                                     │
│  Runtime Flow:                                                      │
│  1. Retrieve token from AWS Secrets Manager (via IAM role)          │
│  2. Make HTTPS POST request to serving endpoint                     │
│  3. Include token in Authorization header                           │
│                                                                     │
│  Example API Call:                                                  │
│  POST https://dbc-6dca8e8f-4084.cloud.databricks.com/               │
│       serving-endpoints/conversation_monitoring/invocations         │
│                                                                     │
│  Headers:                                                           │
│    Authorization: Bearer dapiXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX       │
│    Content-Type: application/json                                   │
│                                                                     │
│  Body:                                                              │
│    {                                                                │
│      "inputs": ["input data for model inference"]                   │
│    }                                                                │
└─────────────────────────────────────────────────────────────────────┘
```

## Adding a New Service Principal

The infrastructure uses a scalable `for_each` pattern. To add a new service principal, simply add an entry to the `serving_endpoint_access` map in `terraform.tfvars`:

```hcl
# terraform/accounts/ctl-databricks/ctl-datascience/terraform.tfvars

serving_endpoint_access = {
  # Existing service principal
  guided_simulations = {
    endpoints = [
      "conversation_monitoring",
      "summary",
      "texter_simulator",
      "message_monitoring",
      "texter_simulator_training",
      "texter_simulator_staging"
    ]
    token_comment = "Guided Simulations API access for serving endpoints"
  }
  
  # Add new service principal here
  new_service = {
    endpoints        = ["endpoint1", "endpoint2"]
    token_comment    = "New service API access"
    permission_level = "CAN_QUERY"  # optional, defaults to CAN_QUERY
  }
}
```

This will automatically create:
- A new service principal named `new_service`
- An OBO token stored at `/databricks/ctl-datascience/new_service/token`
- `CAN_QUERY` permissions on the specified endpoints

### Infrastructure Module Details

#### Module: `terraform/modules/databricks/service-principal`

Creates service principals with OBO tokens:

**Key Resources Created:**
- `databricks_service_principal` - The service principal identity
- `databricks_group_member` - Adds SP to can-use-pat group
- `databricks_obo_token` - Generates the OBO token
- `aws_secretsmanager_secret_version` - Stores token in AWS Secrets Manager
- `databricks_access_control_rule_set` - Defines who can manage the SP

#### Module: `terraform/modules/databricks/serving-endpoint`

Grants permissions on serving endpoints:

**Key Resources Created:**
- `databricks_permissions` - Grants permission level on each endpoint

#### Module: `terraform/modules/aws-secret-manager`

Creates secrets in AWS Secrets Manager:

**Key Resources Created:**
- `aws_secretsmanager_secret` - The secret container
- `aws_secretsmanager_secret_version` - The secret value (placeholder, updated by service-principal module)

### Token Lifecycle Management

**Token Properties:**
- **Lifetime**: Configurable (default: 1 year / 31536000 seconds)
- **Expiration**: Can be set to never expire (0 seconds) or specific duration
- **Scope**: Workspace-level (only valid for ctl-datascience workspace)
- **Revocation**: Can be manually revoked in Databricks UI or via API

**Token Rotation Process:**
1. Run `terraform apply` in `terraform/accounts/ctl-databricks/ctl-datascience/`
2. Terraform will regenerate the OBO token (new value)
3. New token automatically stored in AWS Secrets Manager (overwrites old value)
4. Applications retrieve new token on next secrets fetch
5. Old token is automatically invalidated

**Important:** Token rotation should be coordinated with consuming applications to ensure minimal service disruption.

## Operational Considerations

### Ownership & Management

This infrastructure is **owned by Hermes**, not Wakanda. The service principals and tokens are managed through the Hermes repository to maintain separation of concerns:

- **Hermes**: Infrastructure for API access, service principals, tokens
- **Wakanda**: Databricks workspace resources (jobs, clusters, pipelines, endpoints)

### Safe Operations (No Token Impact)
- ✅ Deploy unrelated Databricks resources in Wakanda
- ✅ Deploy other service principals with different names
- ✅ Modify serving endpoint configurations
- ✅ Deploy to other workspaces

### Operations That WOULD Affect Token
- ❌ Destroying/recreating this specific service principal
- ⚠️ Removing PAT group membership
- ❌ Manual token revocation in Databricks UI
