# 0007: Use Datadog for API Gateway Observability

* Status: *proposed*
* Date Created: 2026-01-28
* Deciders: Eliseo Moreno, [TBD - need reviewers]
* Informed: Data Engineering

## Context

The `convosim-api` API Gateway in the preprod account sends logs to CloudWatch (access logs and execution logs). We need to centralize observability in Datadog, our primary monitoring tool, to enable effective on-call debugging, alerting, and incident investigation.

The Datadog AWS Integration is already configured for multiple AWS accounts at CTL. API Gateway metrics are already available in Datadog. However, logs are not being forwarded, limiting our ability to debug specific requests and investigate incidents.

Requirements:
- Hours of latency acceptable (near real-time is a bonus)
- Cost-effective and simple solution
- Minimal maintenance overhead
- Terraform-managed infrastructure

## Decision Drivers

- On-call effectiveness: ability to debug specific requests and trace errors
- Cost: minimize AWS and Datadog expenses
- Simplicity: reduce operational overhead and maintenance
- Visibility: balance between metrics (trends/alerts) and logs (investigation)
- Existing infrastructure: leverage already-configured AWS Integration

## Considered Options

### 1. Metrics Only (AWS Integration)

**Documentation:** [Datadog AWS Integration](https://docs.datadoghq.com/integrations/amazon-web-services/)

Use only the existing Datadog AWS Integration to collect CloudWatch metrics (`aws.apigateway.*`).

### 2. Logs Only (Forwarder Lambda)

**Documentation:** [Datadog Forwarder](https://docs.datadoghq.com/logs/guide/forwarder/)

Use only the Datadog Forwarder Lambda to forward CloudWatch logs, without the AWS Integration for metrics.

### 3. Amazon Data Firehose

**Documentation:** [Send AWS Services Logs with Datadog Amazon Data Firehose Destination](https://docs.datadoghq.com/logs/guide/send-aws-services-logs-with-the-datadog-kinesis-firehose-destination/)

Use Amazon Data Firehose with Datadog as destination to stream logs directly.

**Why not chosen:** Recommended by Datadog for **high-volume** log streaming. Our API Gateway log volume is low, making Firehose overkill. Setup is more complex (Firehose delivery stream, subscription filters, IAM roles, backup S3 bucket). No real benefit over the simpler Forwarder Lambda approach for our use case.

### 4. S3 Export + Forwarder Lambda

**Documentation:** [Send AWS Services Logs with Datadog Lambda Function](https://docs.datadoghq.com/logs/guide/send-aws-services-logs-with-the-datadog-lambda-function/)

Export CloudWatch logs to S3 on a schedule, then use Forwarder Lambda to read from S3.

**Why not chosen:** Adds hours of latency (scheduled exports) with no cost benefit. Introduces additional moving parts (S3 bucket, export task, EventBridge schedule). More complex than direct CloudWatch subscription with no advantages for our requirements.

## Decision

We will use **Datadog AWS Integration for metrics AND Datadog Forwarder Lambda for logs**.

This hybrid approach provides:
- **Metrics** (via AWS Integration): Pre-aggregated data for dashboards, alerting, and latency analysis — **already available**
- **Logs** (via Forwarder Lambda): Request-level details for debugging, correlation, and security investigation — **new capability**

The Forwarder Lambda provides **near real-time** log delivery to Datadog (seconds to minutes latency).

We accept minor data redundancy (request counts, error counts available in both) because:
- Cost is negligible
- Metrics are faster to query for dashboards
- Logs provide investigation capability that metrics cannot

### Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                                 AWS                                 │
│                                                                     │
│  ┌──────────────┐     ┌─────────────────────────────────────────┐   │
│  │ API Gateway  │────▶│ CloudWatch Logs (3-day retention)       │   │
│  │ convosim-api │     │  • /aws/apigateway/convosim-api/{stage} │   │
│  └──────┬───────┘     │  • API-Gateway-Execution-Logs_{id}/...  │   │
│         │             └──────────────────┬──────────────────────┘   │
│         │                                │                          │
│         │                                │ Subscription Filter      │
│         ▼                                ▼                          │
│  ┌──────────────┐     ┌──────────────────────────────────────┐      │
│  │ CloudWatch   │     │ Datadog Forwarder Lambda             │      │
│  │ Metrics      │     │ (forwards logs to Datadog)           │      │
│  └──────┬───────┘     └──────────────────┬───────────────────┘      │
│         │                                │                          │
└─────────┼────────────────────────────────┼──────────────────────────┘
          │                                │
          │ AWS Integration                │ HTTPS
          │ (pulls metrics)                │ (pushes logs)
          │ [ALREADY CONFIGURED]           │ [NEW]
          ▼                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                            Datadog                                  │
│                                                                     │
│  ┌────────────────────┐      ┌────────────────────────────────┐     │
│  │ Metrics            │      │ Logs                           │     │
│  │ • aws.apigateway.* │      │ • source:api_gateway           │     │
│  │ • Dashboards       │      │ • Searchable by requestId      │     │
│  │ • Alerts           │      │ • Error investigation          │     │
│  └────────────────────┘      └────────────────────────────────┘     │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### Log Forwarding Method

Manual Terraform subscriptions (not account-level) since we have a single API Gateway with known, stable log group names.

### CloudWatch Retention

Reduce from 30 days to **3 days**. CloudWatch becomes a transit buffer; Datadog is the source of truth. 3 days provides weekend coverage if the forwarder fails.

### Logging Configuration by Environment

| Setting | Dev | Prod |
|---------|-----|------|
| `logging_level` | `INFO` | `ERROR` |
| `data_trace_enabled` | `true` | `false` |
| `metrics_enabled` | `true` | `true` |
| Access logs | Always on | Always on |

**Rationale:**
- **Dev**: Verbose logging (`INFO` + request/response bodies) for development debugging
- **Prod**: Minimal logging (`ERROR` only, no bodies) for security, compliance, and cost

### PII Management

Access logs and execution logs may contain Personally Identifiable Information (PII). This section documents how PII is handled by environment.

#### Access Log Fields

| Field | PII? | Action |
|-------|:----:|--------|
| `requestId` | No | Keep - UUID, not identifiable |
| `ip` (sourceIp) | **Yes** | **Remove** - PII under GDPR |
| `caller` | No | Keep - empty unless IAM auth |
| `user` | No | Keep - empty unless IAM auth |
| `requestTime` | No | Keep |
| `httpMethod` | No | Keep |
| `resourcePath` | No | Keep - no user IDs in paths |
| `status` | No | Keep |
| `responseLength` | No | Keep |

**Decision:** Remove `ip` (source IP) from access logs to avoid storing PII in CloudWatch and Datadog. This trades off security investigation capability (identifying source of attacks) for privacy compliance.

#### Execution Logs (Request/Response Bodies)

| Environment | `data_trace_enabled` | PII Risk | Mitigation |
|-------------|:--------------------:|----------|------------|
| **Dev** | `true` | Medium | Synthetic data only (see assumptions) |
| **Prod** | `false` | None | Bodies never logged |

#### Assumptions

- **Dev environment uses only synthetic/test data.** No real user conversations or PII should flow through the dev stage. If this assumption changes, `data_trace_enabled` must be set to `false` in dev.
- **Prod never logs request/response bodies.** The `data_trace_enabled = false` setting ensures no conversation content is captured.

### Cost

**Metrics:** The Datadog AWS Integration for API Gateway metrics is already configured across CTL AWS accounts. No additional cost beyond current state.

**Logs (new cost):** The Forwarder Lambda cost is negligible:

| Component | Cost |
|-----------|------|
| Lambda requests | $0.20 per 1M requests |
| Lambda compute | $0.0000166667 per GB-second |

**AWS Lambda Free Tier (always free, doesn't expire):**
- 1 million requests/month
- 400,000 GB-seconds/month

For typical API Gateway volumes, the Forwarder Lambda will remain within free tier.

## Consequences

### Positive

- Full observability in Datadog: dashboards, alerts, and investigation in one tool
- Near real-time log delivery (seconds to minutes)
- On-call engineers can debug specific requests using requestId, path, status
- Latency metrics available for SLO tracking (not in logs)
- Request correlation across services via requestId
- Reduced CloudWatch storage costs (3-day vs 30-day retention)
- Leverages existing AWS Integration (no new metrics setup needed)

### Negative

- Minor data redundancy between metrics and logs (count, error rates)
- Requires maintaining Forwarder Lambda (though Datadog maintains the code)
- Two subscription filters to manage per API Gateway stage
- Limited security investigation capability (no source IP tracking) due to PII compliance decision

### Risks

- Forwarder Lambda failure could cause log loss
  - Mitigation: 3-day CloudWatch retention provides buffer for replay
  - Mitigation: Monitor Forwarder Lambda errors in Datadog
- Datadog log ingestion costs could grow with traffic
  - Mitigation: Monitor log volume; consider sampling if needed

---

This ADR serves as the formal architectural decision record for Datadog and API Gateway integration as the observability layer for AWS logs.
