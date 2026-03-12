# ConvoSim API Consumer Guide

## Base URL

| Environment | Base URL |
|-------------|----------|
| Dev (preprod) | `https://api.ai-services-dev.crisistextline.org` |

## Authentication

All requests require an API key passed via the `x-api-key` header. Keys are managed in Terraform and stored in AWS Secrets Manager.

| Team | Key Name | Secret Path |
|------|----------|-------------|
| Data Engineering | `dataeng-dev-key` | `convosim/api-gateway/keys/dataeng-dev-key` |
| VLM | `vlm-dev-key` | `convosim/api-gateway/keys/vlm-dev-key` |

## Available Endpoints

| Endpoint | Method | Path |
|----------|--------|------|
| Texter Simulator (v1) | POST | `/api/v1/texter_simulator` |
| Texter Simulator (v2) | POST | `/api/v2/texter_simulator` |
| Message Monitoring | POST | `/api/v1/message_monitoring` |
| Conversation Monitoring | POST | `/api/v1/conversation_monitoring` |
| Summary Invocation | POST | `/api/v1/summary/invocation` |
| Texter Simulator Training | POST | `/api/v1/texter_simulator_training` |

## Example Request

```bash
curl -X POST \
  -H "x-api-key: <your-api-key>" \
  -H "Content-Type: application/json" \
  -d '{"inputs": ["your input data"]}' \
  https://api.ai-services-dev.crisistextline.org/api/v2/texter_simulator
```

## Retrieving Your API Key

**AWS CLI:**
```bash
aws --profile <your-profile> secretsmanager get-secret-value \
  --secret-id "convosim/api-gateway/keys/<key-name>" \
  --query 'SecretString' --output text
```

**AWS Console:**
1. Go to AWS Secrets Manager in the preprod account
2. Search for `convosim/api-gateway/keys/<key-name>`
3. Click "Retrieve secret value"

## Error Responses

| Status | Cause |
|--------|-------|
| 403 | Missing or invalid `x-api-key` header, or undefined route |
| 429 | Rate limit exceeded (default: 100 rps steady, 200 burst) |
| 500 | Backend Lambda or Databricks serving endpoint error |

## Rate Limits

All API keys share a usage plan with the following defaults:

- **Steady-state rate**: 100 requests per second
- **Burst**: 200 requests

## Architecture Reference

For details on the API Gateway architecture, routing, CORS, and how to add new routes, see [Conversation Simulator API Gateway Architecture](./conversation-simulator-api-gateway-architecture.md).
