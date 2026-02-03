# CTL-Prod Databricks Infrastructure

Terraform configuration for the ctl-prod Databricks workspace.

## Workspace Details

| Parameter | Value |
|-----------|-------|
| Workspace | ctl-prod |
| Workspace ID | 8325806705324807 |
| Databricks Host | dbc-4c23fcf2-fac4.cloud.databricks.com |
| AWS Region | us-east-1 |
| Environment | prod |

## Resources Managed

### Serving Endpoints
- **message_monitoring_llm**: ML serving endpoint for message monitoring
  - Model: `ctl_prod_presentation.served_models.message_monitoring_llm`
  - Workload: Small / GPU_XLARGE_8
  - Throughput: 0-19000 tokens/sec (0-106 DBU, scale to zero enabled)
  - Permissions: data-science (CAN_QUERY), data-eng (CAN_VIEW)
  - Configuration matches requirements for production usage

### Service Principals
- **message-monitoring-endpoint**: Service principal with OBO token for endpoint authentication
  - Token stored in AWS Secrets Manager: `ctl-prod/api/v1/message_monitoring/service-principal-token`
  - Access: data-eng group

## State Management

- **Backend**: S3 bucket `hermes-ctl-databricks-terraform-state`
- **Key**: `accounts/ctl-databricks/ctl-prod/terraform.tfstate`
- **Locking**: S3-native state locking (no DynamoDB)

## Deployment

This infrastructure is managed by Spacelift:
- **Stack**: Created via `terraform/spacelift/ctl-databricks/ctl-prod`
- **Auto-deploy**: Enabled on merge to main
- **IAM Role**: `hermes-ctl-databricks-spacelift-deploy`

### Local Development

```bash
# Initialize
tofu init

# Plan changes
tofu plan

# Apply (Spacelift only in prod)
tofu apply
```

## Data Science Workflows

Data Scientists can update model versions via:
1. Databricks UI: Navigate to Serving → message_monitoring_llm → Edit
2. Databricks SDK: 
   ```python
   w.serving_endpoints.update_config(
       name="message_monitoring_llm",
       served_entities=[{"entity_version": "2", ...}]
   )
   ```

Terraform ignores changes to `served_models` to prevent drift from DS updates.

## Access Control

- **data-science group**: CAN_QUERY (invoke endpoint, update config)
- **data-eng group**: CAN_VIEW (monitoring, debugging)
- **message-monitoring-endpoint SP**: CAN_MANAGE (full control via OBO token)

## Integration with Lambda

The ConvoSim Lambda in AWS reads endpoint configuration from SSM:
- Endpoint URL: `ctl-prod/api/v1/message_monitoring/endpoint_url`
- OBO Token ARN: `ctl-prod/api/v1/message_monitoring/endpoint_bearer_token_link`

These parameters will be created in a future PR.
