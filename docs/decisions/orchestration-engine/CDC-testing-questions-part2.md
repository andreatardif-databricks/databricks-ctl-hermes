# CDC Vendor Deep-Dive: Advanced & Operational Questions

## Checkpointing & Replay

- **Checkpointing/replay** → “How are checkpoints managed, and how would we replay from a specific WAL offset or timestamp?”
- **Backfill & catch-up behavior** → “If a pipeline lags for hours or days, how does the system catch up, and what controls exist to throttle backfills?”
- **Flow isolation** → “If one flow misbehaves, how do you prevent it from impacting other flows in the same tenant?”

## Schema Evolution & Data Correctness

- **Column add/drop/rename** → “How does the tool handle schema changes like add/drop/rename at the source without breaking downstream pipelines?”
- **Type change handling** → “What happens if a column type changes (e.g., int → bigint)? Can the tool auto-cast or flag it gracefully?”
- **Deduplication support** → “What mechanisms are in place to deduplicate events, and how much control do we have over the keys used?”
- **Tombstone / soft delete handling** → “How does the tool propagate deletes or tombstones from sources like Postgres CDC into destinations?”
- **Downstream partitioning & file formats** → “For object store sinks like S3, how much control do we have over file format (Parquet/Delta) and partitioning strategy?”

## Observability & Ops

- **Structured logs w/ correlation IDs** → “Do pipeline logs include correlation IDs that let us trace a record end-to-end?”
- **Metrics (latency, lag, error rate)** → “What metrics are exposed by the API, and can we query them per connector/flow?”
- **Alerting integrations** → “Are native alerting hooks provided (e.g., Slack/PagerDuty), or do we need to build our own off metrics APIs?”
- **Dead-letter queues** → “When records fail schema validation, where are they stored, and how can we replay them?”
- **Retry policies configurable** → “Are retry policies configurable per flow, including exponential backoff and max attempts?”

## Scalability & Limits

- **Clear quotas documented** → “What throughput/concurrency quotas exist today, and how are they enforced in cloud vs private deployments?”
- **Horizontal scaling supported** → “How does the tool scale capture/materialization tasks horizontally, and what configuration is exposed?”
- **Flow isolation (noisy neighbor)** → “In multi-tenant cloud, how are workloads isolated to prevent heavy flows from degrading others?”

## Interoperability

- **Writes open formats** → “For file destinations like S3, can the tool natively output Parquet or Delta formats?”
- **Export/backup of configs/state** → “How do we back up pipeline state and rehydrate in a new deployment?”
- **Migration path available** → “If we later migrate off this tool, how portable are pipeline definitions and state?”

## Support & Compliance

- **SLA defined** → “What SLAs do you provide for uptime, response, and time-to-resolution under enterprise contracts?”
- **Enterprise support** → “Do you provide named TAMs or escalation paths for enterprise customers?”
- **Compliance certifications** → “Which certifications (SOC2, ISO, HIPAA, GDPR) do you hold, and are audit reports available?”
- **Immutable audit logs** → “Are immutable audit logs of pipeline changes and access events provided?”
- **Data retention controls** → “How long are logs/intermediate data retained, and can retention be configured?”

---

## Additional Product Details

### estuary.dev
- Development findings: (See separate doc for detailed build findings)
- Website: [www.estuary.dev](https://www.estuary.dev)
  - Product overview: [A New Reference Architecture for Change Data Capture (CDC)](https://blog.estuary.dev/a-new-reference-architecture-for-change-data-capture-cdc/)
  - Deployment models: [Estuary Flow Deployment Options: Public, Private & BYOC](https://blog.estuary.dev/estuary-flow-deployment-options-public-private-and-byoc/)
