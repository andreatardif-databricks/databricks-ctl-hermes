# ML Team Serving Endpoint Access Architecture

## Overview

This document describes the current architecture for providing ML Team with programmatic access to Databricks serving endpoints in the ctl-datascience workspace. The solution uses a Databricks Service Principal with an OBO (On-Behalf-Of) token for authentication.

## Required Endpoints

The ML Team requires access to the following serving endpoints:

1. `conversation_monitoring` - https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/conversation_monitoring/invocations
2. `summary` - https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/summary/invocations
3. `texter_simulator` - https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator/invocations
4. `message_monitoring` - https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/message_monitoring/invocations
5. `texter_simulator_training` - https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator_training/invocations
6. `texter_simulator_staging` - https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator_staging/invocations

## Authentication Method: Service Principal OBO Token

### What is an OBO Token?

An **OBO (On-Behalf-Of) Token** is a Databricks Personal Access Token (PAT) that is programmatically generated for a Service Principal. It allows applications to authenticate with Databricks APIs "on behalf of" the service principal.

**Token Format:**
```
dapi[32-35 hexadecimal characters]
Example: dapiXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX (placeholder - not a real token)
```

### How OBO Tokens Provide Endpoint Access

```
┌─────────────────────────────────────────────────────────────────────┐
│                    DATABRICKS WORKSPACE                              │
│                   (ctl-datascience)                                  │
│                                                                      │
│  ┌────────────────────────────────────────────────────────────┐    │
│  │ Service Principal: ctl-datascience-us-east-1-ml-team-      │    │
│  │                    api-access                               │    │
│  │                                                             │    │
│  │ Properties:                                                 │    │
│  │ • application_id: <uuid>                                   │    │
│  │ • Member of: ctl-datascience-us-east-1-can-use-pat group   │    │
│  │ • OBO Token Generated: dapi[...]                           │    │
│  └────────────────────────────────────────────────────────────┘    │
│                           │                                         │
│                           │ has permissions                         │
│                           ▼                                         │
│  ┌────────────────────────────────────────────────────────────┐    │
│  │ Serving Endpoints (6 endpoints)                            │    │
│  │                                                             │    │
│  │ Each endpoint has permission:                              │    │
│  │ • service_principal_name: <application_id>                 │    │
│  │ • permission_level: CAN_QUERY                              │    │
│  └────────────────────────────────────────────────────────────┘    │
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
│                         HERMES REPOSITORY                            │
│                    (Infrastructure as Code)                          │
│                                                                      │
│  terraform/accounts/ctl-databricks/ctl-datascience-ml-api/         │
│  ├── main.tf              (Service Principal + Permissions)         │
│  ├── providers.tf         (Databricks & AWS providers)              │
│  ├── variables.tf         (Configuration parameters)                │
│  ├── outputs.tf           (Service principal details)               │
│  └── terraform.tfvars     (Environment-specific values)             │
│                                                                      │
│  Uses Module: terraform/modules/databricks/service-principal        │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              │ terraform apply
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    DATABRICKS WORKSPACE                              │
│                   ctl-datascience (1318538007099837)                │
│                   dbc-6dca8e8f-4084.cloud.databricks.com            │
│                                                                      │
│  Resources Created:                                                  │
│  • Service Principal: ctl-datascience-us-east-1-ml-team-api-access │
│  • Group Membership: ctl-datascience-us-east-1-can-use-pat         │
│  • OBO Token: dapi[32chars]                                        │
│  • Permissions: CAN_QUERY on 6 serving endpoints                   │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              │ token stored
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    AWS SECRETS MANAGER                               │
│                    (ctl-databricks account: 135624721198)           │
│                                                                      │
│  Secret: /databricks/ctl-datascience/ml-team-api-access/token      │
│  Value: dapiXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX                       │
│  Type: SecureString                                                  │
│  Tags: { Purpose: "ml-team-api-access", Team: "ml-team" }          │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              │ ML Team retrieves
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    ML TEAM APPLICATIONS                              │
│                                                                      │
│  Runtime Flow:                                                       │
│  1. Retrieve token from AWS Secrets Manager (via IAM role)         │
│  2. Make HTTPS POST request to serving endpoint                     │
│  3. Include token in Authorization header                           │
│                                                                      │
│  Example API Call:                                                   │
│  POST https://dbc-6dca8e8f-4084.cloud.databricks.com/              │
│       serving-endpoints/conversation_monitoring/invocations         │
│                                                                      │
│  Headers:                                                            │
│    Authorization: Bearer dapiXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX      │
│    Content-Type: application/json                                   │
│                                                                      │
│  Body:                                                               │
│    {                                                                 │
│      "inputs": ["input data for model inference"]                   │
│    }                                                                 │
└─────────────────────────────────────────────────────────────────────┘
```

### Infrastructure Module Details

#### Existing Module: `terraform/modules/databricks/service-principal`

This module handles all service principal creation and OBO token generation:

**Key Resources Created:**
- `databricks_service_principal` - The service principal identity
- `databricks_group_member` - Adds SP to can-use-pat group
- `databricks_obo_token` - Generates the OBO token
- `aws_secretsmanager_secret_version` - Stores token in AWS Secrets Manager
- `databricks_access_control_rule_set` - Defines who can manage the SP itself

**Key Configuration Parameters:**
```hcl
module "ml_team_api_access_sp" {
  source = "../../../modules/databricks/service-principal"
  
  # Naming
  service_display_name = "ml-team-api-access"
  workspace_name       = "ctl-datascience"
  region               = "us-east-1"
  
  # OBO Token Generation
  create_obo_token            = true
  add_to_pat_group            = true
  obo_token_comment           = "ML Team API access for serving endpoints"
  obo_token_lifetime_seconds  = 31536000  # 1 year
  
  # AWS Secrets Manager Storage
  secret_manager_arn_for_sp_token = aws_secretsmanager_secret.ml_api_token.arn
  
  # Access Control (who can manage this service principal)
  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.data_eng.acl_principal_id
      ]
    }
  ]
}
```

#### New Resource: Serving Endpoint Permissions

The permissions to invoke serving endpoints will be added inline in `main.tf`:

```hcl
# Data source to look up existing serving endpoints
data "databricks_serving_endpoint" "conversation_monitoring" {
  name = "conversation_monitoring"
}

data "databricks_serving_endpoint" "summary" {
  name = "summary"
}

# ... (repeat for all 6 endpoints)

# Grant CAN_QUERY permission to service principal on each endpoint
resource "databricks_permissions" "conversation_monitoring" {
  serving_endpoint_id = data.databricks_serving_endpoint.conversation_monitoring.serving_endpoint_id
  
  access_control {
    service_principal_name = module.ml_team_api_access_sp.application_id
    permission_level       = "CAN_QUERY"
  }
}

# ... (repeat for all 6 endpoints)
```

### Token Lifecycle Management

**Token Properties:**
- **Lifetime**: Configurable (default: 1 year / 31536000 seconds)
- **Expiration**: Can be set to never expire (0 seconds) or specific duration
- **Scope**: Workspace-level (only valid for ctl-datascience workspace)
- **Revocation**: Can be manually revoked in Databricks UI or via API

**Token Rotation Process:**
1. Identify need for rotation (expiration, security incident, or planned maintenance)
2. Run `terraform apply` in `ctl-datascience-ml-api/` directory
3. Terraform will regenerate the OBO token (new value)
4. New token automatically stored in AWS Secrets Manager (overwrites old value)
5. ML Team applications retrieve new token on next secrets fetch
6. Old token is automatically invalidated

**Important:** Token rotation should be coordinated with ML Team to ensure minimal service disruption.

## Operational Considerations

### Impact of Wakanda Deployments

**Question:** Will deploying resources in Wakanda affect the OBO token?

**Answer:** Generally **NO**, with important caveats:

#### Safe Operations (No Token Impact):
- ✅ Deploy unrelated Databricks resources (jobs, clusters, DLT pipelines)
- ✅ Deploy other service principals with different names
- ✅ Modify serving endpoint configurations (models, scaling, routes)
- ✅ Update endpoint permissions (as long as service principal retains CAN_QUERY)
- ✅ Deploy to other workspaces

#### Operations That WOULD Affect Token:
- ❌ **Destroying/recreating this specific service principal** in Wakanda
  - If Wakanda manages a service principal with the same name
  - If Terraform state shows resource needs replacement
  
- ⚠️ **Concurrent management** of the same service principal
  - Hermes and Wakanda should NOT both manage this SP
  - Use clear naming conventions to avoid conflicts
  
- ⚠️ **Removing PAT group membership**
  - If SP is removed from can-use-pat group, token becomes invalid
  
- ❌ **Manual token revocation** in Databricks UI
  - Anyone with admin access can manually revoke tokens

#### Mitigation Strategy:
1. **Single Source of Truth**: This service principal is **owned by Hermes**, not Wakanda
2. **Naming Convention**: Use prefix `ml-team-api-access` which Wakanda won't conflict with
3. **Documentation**: Clearly document in both repos which owns this resource
4. **Terraform State**: Maintain separate state files between Hermes and Wakanda

### Monitoring & Alerting

**Recommended Monitoring:**
1. **Token Expiration**
   - Set up alerts 30 days before token expiration
   - Monitor via AWS Secrets Manager or Databricks API

2. **API Usage**
   - Track endpoint invocation counts
   - Monitor for authentication failures (401/403 errors)
   - Set up alerts for unusual usage patterns

3. **Service Principal Health**
   - Verify SP remains active in Databricks
   - Monitor PAT group membership
   - Check endpoint permissions remain valid

**Datadog Integration:**
```yaml
# Example Datadog monitor configuration
monitors:
  - name: "ML Team Databricks Token Expiration"
    type: metric alert
    query: "days_until_expiration < 30"
    message: "ML Team Databricks OBO token expires in {{value}} days"
    tags:
      - team:ml-team
      - service:databricks-api
```
