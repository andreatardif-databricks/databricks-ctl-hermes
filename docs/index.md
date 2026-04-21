# Hermes

Hermes is CrisisTextLine's data engineering platform — CDC pipelines, AI/ML API services, and infrastructure for moving data from operational systems to Databricks workspaces.

## Key Components

| Component | Language | Description |
|-----------|----------|-------------|
| **ConvoSim API infrastructure** (`terraform/accounts/{preprod,prod}/shared-infrastructure/`) | Terraform | API Gateway + Lambda + DNS for AI/ML endpoints (conversation simulation, summarization, quality monitoring). Lambda source code lives in the [Forge repo](https://github.com/CrisisTextLine/forge) under `lambdas/endpoint_api/`. |
| **Chimera CDC Reader** (`lambdas/chimera-cdc-reader`) | Python | Change Data Capture reader for Chimera's PostgreSQL database |
| **KHP Webchat Export** (`lambdas/khp-webchat-export`) | Go 1.23 | Lambda for exporting KHP webchat data |

## APIs

Hermes exposes the ConvoSim API through two access patterns. Interactive Swagger UI is available in the Backstage catalog under the hermes component's API tab.

- **API Gateway** — production access via `api.ai-services-{env}.crisistextline.org`
- **Databricks Direct** — Databricks workspace users can invoke the underlying serving endpoints directly

See the [API Consumer Guide](mlops/convosim-api-consumer-guide.md) and [API Gateway Architecture](mlops/convosim-api-gateway-architecture.md) for details.

## Quick Links

- [Developer Setup](DEVELOPER_SETUP.md)
- [Testing Guide](TESTING_GUIDE.md)
- [Branching Strategy](branching-strategy.md)
- [Architecture Decision Records](adrs/)
