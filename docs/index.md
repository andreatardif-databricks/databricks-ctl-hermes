# Hermes

Hermes is CrisisTextLine's data engineering platform — CDC pipelines, AI/ML API services, and infrastructure for moving data from operational systems to Databricks workspaces.

## Key Components

| Component | Language | Description |
|-----------|----------|-------------|
| **ConvoSim API** (`lambdas/endpoint_api`) | Python 3.12 | AI/ML endpoints for conversation simulation, summarization, and quality monitoring |
| **Chimera CDC Reader** (`lambdas/chimera-cdc-reader`) | Python | Change Data Capture reader for Chimera's PostgreSQL database |
| **KHP Webchat Export** (`lambdas/khp-webchat-export`) | Go 1.23 | Lambda for exporting KHP webchat data |

## APIs

Hermes exposes the ConvoSim API through three access patterns. Interactive Swagger UI is available in the Backstage catalog under the hermes component's API tab.

- **API Gateway** — production access via `api.ai-services-{env}.crisistextline.org`
- **Lambda Function URL** — direct Lambda invocation
- **Databricks Direct** — Databricks workspace access (dev only)

See the [API Consumer Guide](mlops/convosim-api-consumer-guide.md) and [API Gateway Architecture](mlops/convosim-api-gateway-architecture.md) for details.

## Quick Links

- [Developer Setup](DEVELOPER_SETUP.md)
- [Testing Guide](TESTING_GUIDE.md)
- [Branching Strategy](branching-strategy.md)
- [Architecture Decision Records](adrs/)
