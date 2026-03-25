# Databricks Multi-Tenancy Architecture
## Affiliate Isolation Design — Crisis Text Line Data Platform

**Status:** Draft for Review  
**Scope:** World stack only (eu-central-1) — US stack is a separate self-contained deployment and is not covered here  
**Consumers:** KHP/Canada, MHI/UK, TAI/Ireland, Aqui Estoy/South America  
**Isolation Requirement:** Complete — no cross-affiliate data visibility at any layer

---

## Background & Approach

CTL operates a self-contained US stack (RedPanda US, Databricks US, Chimera US — out of scope for this document) and a shared **World stack** in `eu-central-1` serving four affiliates. Each affiliate has its own PHP conversation platform MySQL instance. Chimera is deployed in two instances — one for the World stack serving all 4 affiliates, and one for the US stack (out of scope):

| System                    | Database   | Tenancy Model                                                                                   | Deployment                                                                                                                                    |
| ------------------------- | ---------- | ----------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| PHP Conversation Platform | MySQL      | **Single-tenant** — one database per affiliate                                                  | **Regional** — one instance per affiliate, co-located with the affiliate                                                                      |
| Chimera                   | PostgreSQL | **Multi-tenant** — all affiliates in one database, segregated by LIST partitions on `tenant_id` | **Two instances:** `chimera-world` (`eu-central-1`, serves all 4 World affiliates) and `chimera-us` (`us-east-1`, CTL/US only — out of scope) |

All Change Data Capture (CDC) ingestion for both sources is handled by **RedPanda Connect** (Kafka-based; replaces AWS Database Migration Service (DMS)). CTL operates two RedPanda Bring Your Own Cloud (BYOC) clusters:

| Cluster | Region | Serves |
|---|---|---|
| US | `us-east-1` | CTL/US *(separate stack — out of scope)* |
| World | `eu-central-1` | KHP/CA, MHI/UK, TAI/IE, Aqui Estoy/SA |

Because all 4 affiliates share the World RedPanda cluster, **Kafka topic design and Access Control Lists (ACLs) are the isolation boundary within RedPanda**. All three World stack components (chimera-world, RedPanda World, Databricks World) are co-located in `eu-central-1`. Downstream of RedPanda, isolation is enforced by two shared S3 buckets (one for raw ingest, one for the lakehouse), per-affiliate S3 Access Points, AWS Identity and Access Management (IAM) prefix policies, AWS Key Management Service (KMS) keys, and Unity Catalog catalogs per affiliate.

The architecture achieves isolation through four independent layers:
1. **Streaming** — per-affiliate topic namespacing and Kafka ACLs within the World RedPanda cluster
2. **Storage** — two shared S3 buckets (ingest, lakehouse), each with per-affiliate S3 Access Points, IAM prefix policies, and KMS keys
3. **Logical** — separate Unity Catalog catalogs per affiliate, with no cross-catalog grants
4. **Compute** — separate service principals and cluster policies per affiliate

---

## Catalog & Schema Structure

Each affiliate gets a dedicated Unity Catalog catalog. No affiliate catalog is visible to any other affiliate. The CTL platform team has a separate internal catalog for operational use only.

```
metastore: ctl-meta-world  (eu-central-1)
│
├── catalog: ctl_world_khp_ca         ← KHP / Canada
│   ├── schema: bronze               raw CDC from both sources, no transforms applied
│   │   ├── platformdb_*  tables     sourced from MySQL via RedPanda Connect mysql_cdc
│   │   └── chimera_* tables         sourced from PostgreSQL via RedPanda Connect postgres_cdc
│   ├── schema: silver               cleaned, PII scrubbed via PrivateAI, joined across sources
│   ├── schema: gold                 analytics-ready aggregates
│   └── schema: _system              pipeline metadata, audit logs, VRD tracking, routing validation
│
├── catalog: ctl_world_mhi_uk         ← MHI / UK
│   ├── schema: bronze
│   ├── schema: silver
│   ├── schema: gold
│   └── schema: _system
│
├── catalog: ctl_world_tai_ie         ← TAI / Ireland
│   ├── schema: bronze
│   ├── schema: silver
│   ├── schema: gold
│   └── schema: _system
│
├── catalog: ctl_world_aqui_sa        ← Aqui Estoy / South America
│   ├── schema: bronze
│   ├── schema: silver
│   ├── schema: gold
│   └── schema: _system
│
└── catalog: ctl_world_platform       ← CTL Data Platform team only
    ├── schema: ingestion_config      pipeline configs, source-to-target maps, tenant ID registry
    └── schema: pipeline_audit        cross-affiliate operational monitoring (CTL staff only)
```

### Schema Definitions

| Schema | Contents | Who Writes | Who Reads |
|---|---|---|---|
| `bronze` | Raw CDC from MySQL (`platformdb_*`) and Chimera (`chimera_*`). Untransformed. Contains personally identifiable information (PII). | `ctl-world-ingest-{affiliate}` | `ctl-world-transform-{affiliate}`, CTL data team |
| `silver` | PrivateAI-scrubbed, typed, deduplicated. Sources joined where appropriate. Safe for analysis. | `ctl-world-transform-{affiliate}` | `grp-analyst-{affiliate}`, CTL data team |
| `gold` | Aggregated, business-logic-applied tables for dashboards and reporting. | `ctl-world-transform-{affiliate}` | `grp-analyst-{affiliate}`, CTL data team |
| `_system` | Pipeline run logs, data quality metrics, tenant ID routing validation, VRD audit trail, deletion confirmations. | `ctl-world-transform-{affiliate}` | CTL data team only |

---

## Ingestion Architecture

### Overview

All CDC is handled by RedPanda Connect. Both MySQL and PostgreSQL are supported natively:
1. `mysql_cdc` connector: reads the MySQL binlog, emits row-level change events
2. `postgres_cdc` connector: reads the PostgreSQL Write-Ahead Log (WAL) via logical replication, emits row-level change events
3. `stream_snapshot: true` on both connectors handles historical backfill automatically on first run — no separate backfill mechanism required

```
MySQL (KHP)  MySQL (MHI)  MySQL (TAI)  MySQL (AQUI)     Chimera (PostgreSQL)
                                                         chimera-world (all 4 affiliates)
     │             │             │             │                       │
     └─────────────┴─────────────┴─────────────┴───────────────────────┘
                                         │
                         ┌──────────────────────────────────┐
                         │    World RedPanda Cluster (BYOC)  │
                         │    RedPanda Connect CDC           │
                         │                                  │
                         │  Connectors:                     │
                         │    mysql-cdc-khp-ca              │
                         │    mysql-cdc-mhi-uk              │
                         │    mysql-cdc-tai-ie              │
                         │    mysql-cdc-aqui-sa             │
                         │    postgres-cdc-chimera-world    │
                         │      (all 4 affiliates)          │
                         │                                  │
                         │  Topics (per-affiliate prefix):  │
                         │    khp_ca.platformdb.{table}            │
                         │    khp_ca.chimera.{table}        │
                         │    mhi_uk.platformdb.{table}            │
                         │    mhi_uk.chimera.{table}        │
                         │    tai_ie.platformdb.{table}            │
                         │    tai_ie.chimera.{table}        │
                         │    aqui_sa.platformdb.{table}           │
                         │    aqui_sa.chimera.{table}       │
                         │                                  │
                         │  Kafka ACLs:                     │
                         │    ctl-world-ingest-{affiliate}  │
                         │    READ on {affiliate}.* only    │
                         └──────────────┬───────────────────┘
                                        │
          Per-affiliate consumers (ctl-world-ingest-{affiliate})
                                        │
          ┌──────────┬──────────┬───────┴───────┬──────────┐
          ↓          ↓          ↓                ↓
  ap-ingest-    ap-ingest-  ap-ingest-    ap-ingest-    ← S3 Access Points
  khp-ca        mhi-uk      tai-ie        aqui-sa
  (khp_ca/*)   (mhi_uk/*)  (tai_ie/*)   (aqui_sa/*)
          │          │           │               │
          └──────────┴───────────┴───────────────┘
                               │
               s3://ctl-world-eu-central-1-ingest/
          ↓          ↓          ↓                ↓
  Autoloader    Autoloader   Autoloader     Autoloader
  (reads ingest bucket → writes bronze Delta to lakehouse bucket)
          ↓          ↓          ↓                ↓
  khp_ca.bronze  mhi_uk.bronze  tai_ie.bronze  aqui_sa.bronze
              (s3://ctl-world-eu-central-1-lakehouse/)
          │          │           │               │
  Tenant ID      Tenant ID    Tenant ID      Tenant ID
  validation     validation   validation     validation
          │          │           │               │
  silver / gold  silver / gold  silver / gold  silver / gold
  (PrivateAI)    (PrivateAI)    (PrivateAI)    (PrivateAI)
```

---

### RedPanda Connect: MySQL (PHP Conversation Platform)

Each affiliate has its own MySQL instance. One `mysql_cdc` connector per affiliate, producing to a tenant-namespaced topic prefix.

```yaml
# Example: connector mysql-cdc-khp-ca
input:
  mysql_cdc:
    dsn: "mysql://svc-cdc-khp-ca:pass@khp-mysql-host:3306/conversations"
    stream_snapshot: true
    tables:
      - "conversations"
      - "messages"
      - "users"
      # ... all PHP platform tables

output:
  kafka:
    addresses: ["world-redpanda:9092"]
    topic: 'khp_ca.platformdb.${! meta("table") }'
```

1. One connector per affiliate = clean source isolation from the start
2. No cross-affiliate data ever enters the same topic
3. Topic prefix `{affiliate}.platformdb.*` makes ACL definition trivial

---

### RedPanda Connect: Chimera (PostgreSQL, Multi-Tenant)

One `postgres_cdc` connector connects to `chimera-world` and routes all 4 affiliates via Bloblang on `tenant_id`.

```yaml
# Connector: postgres-cdc-chimera-world
input:
  postgres_cdc:
    dsn: "postgresql://svc-cdc-chimera-world:pass@chimera-world-host:5432/chimera"
    stream_snapshot: true
    slot_name: "redpanda_cdc_slot_world"
    tables:
      - "public.conversations"
      - "public.messages"
      - "public.events"
      # ... all Chimera tables

pipeline:
  processors:
    - bloblang: |
        meta topic = match this.tenant_id {
          "KHP"  => "khp_ca.chimera." + meta("table"),
          "MHI"  => "mhi_uk.chimera." + meta("table"),
          "TAI"  => "tai_ie.chimera." + meta("table"),
          "AQUI" => "aqui_sa.chimera." + meta("table"),
          _      => "chimera.dlq.unknown_tenant"
        }

output:
  kafka:
    addresses: ["world-redpanda:9092"]
    topic: '${! meta("topic") }'
```

> **Note:** The actual `tenant_id` values used in Chimera's LIST partitions must be confirmed and hardcoded into this routing map. The dead-letter queue (`chimera.dlq.unknown_tenant`) must be monitored — any events landing there indicate a new tenant or a data integrity issue.

> **Blast radius note:** A failure or misconfiguration of this single connector affects all 4 affiliates simultaneously. See open question 7 on per-affiliate connector instances.

---

### Kafka ACLs (Isolation Enforcement Within RedPanda)

Topic-level ACLs ensure that even if a consumer is misconfigured, it cannot read another affiliate's topics.

| Service Principal | ACL |
|---|---|
| `ctl-world-ingest-khp-ca` | READ on `khp_ca.*` only |
| `ctl-world-ingest-mhi-uk` | READ on `mhi_uk.*` only |
| `ctl-world-ingest-tai-ie` | READ on `tai_ie.*` only |
| `ctl-world-ingest-aqui-sa` | READ on `aqui_sa.*` only |
| `ctl-world-redpanda-admin` | ADMIN on all topics (CTL platform team only) |

1. RedPanda connector service accounts (`svc-cdc-*`) have WRITE access to their own topic prefixes only
2. No affiliate consumer has READ access to any other affiliate's prefix
3. Dead-letter topics (`chimera.dlq.*`) are READ by CTL platform team only, never affiliate consumers

---

### Tenant ID Routing Validation at Bronze

Because Chimera data originates from a multi-tenant source and is routed in-flight by Bloblang, a mandatory validation step runs at Bronze ingestion for all `chimera_*` tables:

```
For every micro-batch written to ctl_world_{affiliate}.bronze.chimera_*:
  1. Assert ALL rows have tenant_id = expected value for this affiliate
  2. If mismatched tenant_id found:
       → Quarantine rows to ctl_world_{affiliate}._system.chimera_routing_errors
       → Alert CTL data platform (PagerDuty)
       → Do NOT allow rows to propagate to Silver
  3. Log validation result to ctl_world_{affiliate}._system.ingestion_audit
```

This guard catches silent Bloblang misconfiguration before cross-tenant data can propagate downstream.

---

## Ingestion Storage

Raw CDC events from RedPanda Connect land in a dedicated shared S3 ingest bucket before Databricks Autoloader picks them up. This bucket is separate from the lakehouse — its lifecycle is optimized for write-once, read-once data with a short operational window.

### Bucket Structure

```
s3://ctl-world-eu-central-1-ingest/
├── khp_ca/
│   ├── platformdb/{table}/year=X/month=Y/day=Z/   ← MySQL CDC event batches
│   └── chimera/{table}/year=X/month=Y/day=Z/      ← PostgreSQL CDC event batches
├── mhi_uk/
│   ├── platformdb/
│   └── chimera/
├── tai_ie/
│   ├── platformdb/
│   └── chimera/
└── aqui_sa/
    ├── platformdb/
    └── chimera/
```

### Access Points

| Affiliate | Access Point | Scoped Prefix | Writers | Readers |
|---|---|---|---|---|
| KHP / Canada | `ap-ctl-world-ingest-khp-ca` | `khp_ca/*` | `ctl-world-ingest-khp-ca` | `ctl-world-ingest-khp-ca` |
| MHI / UK | `ap-ctl-world-ingest-mhi-uk` | `mhi_uk/*` | `ctl-world-ingest-mhi-uk` | `ctl-world-ingest-mhi-uk` |
| TAI / Ireland | `ap-ctl-world-ingest-tai-ie` | `tai_ie/*` | `ctl-world-ingest-tai-ie` | `ctl-world-ingest-tai-ie` |
| Aqui Estoy / SA | `ap-ctl-world-ingest-aqui-sa` | `aqui_sa/*` | `ctl-world-ingest-aqui-sa` | `ctl-world-ingest-aqui-sa` |

The `ctl-world-ingest-{affiliate}` service principal covers both roles: it writes raw CDC events (consuming from Kafka) and reads them back via Autoloader (writing to bronze Delta in the lakehouse). The access point policy grants PUT + GET on `{affiliate}/*` to this single SP only.

The bucket policy enforces that all access goes through a declared ingest access point — identical pattern to the lakehouse bucket. No direct bucket access.

### KMS

The ingest bucket reuses the per-affiliate KMS keys from the lakehouse. S3 default encryption is per-bucket (a single default key) — it does not enforce per-affiliate keys automatically. The same explicit `SSE-KMS` requirement applies here as on the lakehouse bucket: RedPanda sink must specify the affiliate-specific KMS key on every `PutObject`; Autoloader specifies the same key when reading. The bucket policy `Deny` on `s3:x-amz-server-side-encryption-aws-kms-key-id` (described in the Lakehouse KMS section) applies to this bucket as well. No additional keys are required beyond what the lakehouse already defines.

### Performance

> **Note on request-rate figures:** The numbers below reflect AWS S3 documentation guidance at the time of writing and are not hard SLAs. Verify current limits before capacity planning. See [AWS S3: Performance Guidelines for Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/optimizing-performance.html).

The prefix structure `{affiliate}/{source}/{table}/year=X/month=Y/day=Z/` distributes writes across S3 partitions by table and date — no key randomization needed at current volumes. Each affiliate prefix scales request capacity independently; AWS documentation currently cites a baseline of ~3,500 PUT/sec per prefix before S3 automatically scales further.

For Autoloader, use `cloudFiles.useNotifications = true` (S3 Event Notifications → SQS) rather than directory listing. CDC generates many small files in rapid succession — listing at scale on an active ingest prefix is slow and generates billable LIST requests on every trigger interval. SQS notification delivery latency is < 1 second and cost is negligible.

### Lifecycle

Ingest files are write-once, read-once: Autoloader consumes them within minutes (streaming) or hours (triggered batch), after which they serve only as a replay buffer. There is no benefit to transitioning to Standard-IA — the 30-day minimum duration charge exceeds the per-GB savings on files that expire before the minimum elapses. The policy is a single expiration rule per source prefix, with no storage class transitions:

| Prefix | Storage Class | Expiration |
|---|---|---|
| `{affiliate}/platformdb/` | Standard | Day 30 |
| `{affiliate}/chimera/` | Standard | Day 30 |

1. 30 days is sufficient replay window for any Bronze pipeline failure. If a failure exceeds 30 days, re-ingestion from the source database via `stream_snapshot: true` is the recovery path.
2. Apply a VRD litigation hold exemption: if an affiliate is under active legal hold, object expiration must be blocked for that prefix. Coordinate with the lakehouse VRD deletion jobs — both buckets must honor the same hold status.
3. Confirm RedPanda S3 sink batch file sizes exceed 128 KB before relying on file-size-based lifecycle filters. At default batch settings (64 MB rollover or 5 min timeout), files will exceed 128 KB in all non-trivial traffic conditions.

### Observability

1. **Bytes-in rate** — S3 Storage Lens covers this bucket under the same account-level lens as the lakehouse. A sudden drop in bytes-in per affiliate prefix indicates a connector outage or ACL issue upstream of S3.
2. **Stale file alert** — any file in `{affiliate}/platformdb/` or `{affiliate}/chimera/` older than 2 hours that Autoloader has not consumed should trigger a PagerDuty alert. Indicates an Autoloader job failure before the Bronze routing validation step.
3. **Storage Lens prefix breakdown** — compare `{affiliate}/platformdb/` vs. `{affiliate}/chimera/` daily object counts against RedPanda topic throughput metrics as a passive data completeness check.

---

## Access Matrix

### Privilege Table

| Principal | `bronze` | `silver` | `gold` | `_system` | Other affiliate catalogs |
|---|---|---|---|---|---|
| `ctl-world-ingest-{affiliate}` | READ + WRITE | — | — | WRITE | ❌ None |
| `ctl-world-transform-{affiliate}` | READ | READ + WRITE | WRITE | WRITE | ❌ None |
| `grp-analyst-{affiliate}` | ❌ None | READ | READ | ❌ None | ❌ None |
| `grp-data-platform-ctl` | READ | READ | READ | READ | ✅ All (read, ops only) |
| `grp-data-admin-ctl` | MANAGE | MANAGE | MANAGE | MANAGE | ✅ All |
| Any other affiliate principal | ❌ None | ❌ None | ❌ None | ❌ None | ❌ None |

### Key Access Rules

1. **No affiliate principal has `USE CATALOG` on any other affiliate catalog.** Discovery is blocked at the catalog level — affiliates cannot see that other catalogs exist.
2. **`BROWSE` on affiliate catalogs is restricted to CTL admins only.** Prevents cross-affiliate metadata discovery.
3. **No user credentials run pipelines.** All writes to production schemas are executed by service principals only.
4. **Direct `MODIFY` on production tables is reserved for service principals.** Analysts are read-only at all times.
5. **Bronze is write-locked to `ctl-world-ingest-{affiliate}` only.** Even CTL platform team members cannot write to affiliate Bronze.

### Identity Management Rules

1. All groups are defined and managed in the Identity Provider (Okta), provisioned via System for Cross-domain Identity Management (SCIM) at the **account level**.
2. Groups are never modified directly in Databricks.
3. Service principals are created per function per affiliate and rotated on a defined schedule.
4. No direct grants to individual users. All grants to groups.

---

## Lakehouse Storage

All four affiliates share one S3 lakehouse bucket. Isolation is enforced by **S3 Access Points** (one per affiliate) combined with per-affiliate IAM prefix policies and KMS keys — three independent enforcement layers, equivalent in strength to the four-bucket design.

### Why Access Points Over Raw Prefix Policies

Raw bucket-policy deny conditions are maintainable for 4 affiliates but have two structural weaknesses: the bucket policy is a single shared resource (a misconfigured edit affects all affiliates simultaneously) and bucket policies cap at 20 KB. S3 Access Points give each affiliate a dedicated ARN, DNS endpoint, and independently managed policy:

1. A misconfigured access point policy affects one affiliate only — not the shared bucket policy
2. The bucket policy enforces that all data access must go through a declared access point — no direct bucket access
3. Each access point is an independent Terraform resource with its own lifecycle

### Bucket Structure

```
s3://ctl-world-eu-central-1-lakehouse/
├── khp_ca/          ← KHP / Canada
│   ├── bronze/
│   ├── silver/
│   ├── gold/
│   └── _system/
├── mhi_uk/          ← MHI / UK
│   ├── bronze/
│   ├── silver/
│   ├── gold/
│   └── _system/
├── tai_ie/          ← TAI / Ireland
│   ├── bronze/
│   ├── silver/
│   ├── gold/
│   └── _system/
└── aqui_sa/         ← Aqui Estoy / SA
    ├── bronze/
    ├── silver/
    ├── gold/
    └── _system/
```

### Access Points

| Affiliate | Access Point | Scoped Prefix | IAM Role |
|---|---|---|---|
| KHP / Canada | `ap-ctl-world-khp-ca` | `khp_ca/*` | `databricks-uc-storage-credential-khp-ca` |
| MHI / UK | `ap-ctl-world-mhi-uk` | `mhi_uk/*` | `databricks-uc-storage-credential-mhi-uk` |
| TAI / Ireland | `ap-ctl-world-tai-ie` | `tai_ie/*` | `databricks-uc-storage-credential-tai-ie` |
| Aqui Estoy / SA | `ap-ctl-world-aqui-sa` | `aqui_sa/*` | `databricks-uc-storage-credential-aqui-sa` |

**Access point policy (example: KHP/Canada)**

```json
{
  "Statement": [
    {
      "Sid": "AllowObjectAccess",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::ACCOUNT:role/databricks-uc-storage-credential-khp-ca"
      },
      "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
      "Resource": "arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-khp-ca/object/khp_ca/*"
    },
    {
      "Sid": "AllowListPrefix",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::ACCOUNT:role/databricks-uc-storage-credential-khp-ca"
      },
      "Action": "s3:ListBucket",
      "Resource": "arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-khp-ca",
      "Condition": {
        "StringLike": { "s3:prefix": "khp_ca/*" }
      }
    }
  ]
}
```

Each affiliate's IAM role has `s3:*` scoped to its access point ARN only — it has no ARN reference to any other affiliate's access point.

**Bucket policy: require access point delegation**

All data access is forced through access points. Direct bucket access is denied for all principals except the CTL data admin role:

```json
{
  "Statement": [
    {
      "Sid": "RequireAccessPointDelegation",
      "Effect": "Deny",
      "Principal": "*",
      "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:ListBucket"],
      "Resource": [
        "arn:aws:s3:::ctl-world-eu-central-1-lakehouse",
        "arn:aws:s3:::ctl-world-eu-central-1-lakehouse/*"
      ],
      "Condition": {
        "StringNotLike": {
          "s3:DataAccessPointArn": "arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-*"
        },
        "ArnNotLike": {
          "aws:PrincipalArn": "arn:aws:iam::ACCOUNT:role/ctl-data-admin"
        }
      }
    }
  ]
}
```

### KMS Encryption Isolation

S3 default encryption is configured per-bucket — a single default key for the whole bucket, not per-prefix or per-access-point. It does not enforce per-affiliate KMS isolation automatically. To guarantee that objects under each affiliate prefix are encrypted with only that affiliate's key, all writers (RedPanda sink, Autoloader, Databricks) must **explicitly set `SSE-KMS` with the affiliate-specific key on every `PutObject`**. The bucket policy enforces this with a `Deny` per affiliate prefix using a `StringNotEquals` condition on `s3:x-amz-server-side-encryption-aws-kms-key-id`:

```json
{
  "Sid": "EnforceKMSKey-KHP",
  "Effect": "Deny",
  "Principal": "*",
  "Action": "s3:PutObject",
  "Resource": "arn:aws:s3:::ctl-world-eu-central-1-lakehouse/khp_ca/*",
  "Condition": {
    "StringNotEquals": {
      "s3:x-amz-server-side-encryption-aws-kms-key-id": "arn:aws:kms:eu-central-1:ACCOUNT:key/<khp-ca-key-id>"
    }
  }
}
```

This statement is repeated for each affiliate prefix (`mhi_uk/*`, `tai_ie/*`, `aqui_sa/*`) referencing the corresponding key ARN. Any `PutObject` that presents the wrong KMS key or omits the key entirely is rejected at the bucket layer — so even if an IAM misconfiguration allowed a cross-prefix write, the KMS enforcement would block it.

The bucket has a default KMS key configured for unscoped writes by CTL admin operations only. Affiliate pipeline writes must never rely on the bucket default — explicit key selection is required on every write, and the per-prefix `Deny` enforces this.

No affiliate role has `kms:GenerateDataKey` on another affiliate's key.

| Affiliate | KMS Key |
|---|---|
| KHP / Canada | `ctl-world-khp-ca-lakehouse-key` |
| MHI / UK | `ctl-world-mhi-uk-lakehouse-key` |
| TAI / Ireland | `ctl-world-tai-ie-lakehouse-key` |
| Aqui Estoy / SA | `ctl-world-aqui-sa-lakehouse-key` |

KMS key design aligns with per-affiliate key rotation work already completed by Platform (PLT-337, PLT-277).

### Unity Catalog External Locations

> **URI format note:** S3 access point URIs take the form `s3://arn:aws:s3:REGION:ACCOUNT:accesspoint/AP-NAME/key-prefix/`. The `/object/` segment appears only in IAM policy resource ARNs — it is not part of an S3 URI and will produce invalid paths if included. See [Databricks: Create an external location](https://docs.databricks.com/en/connect/unity-catalog/external-locations.html) and [AWS: Use access points with compatible Amazon S3 operations](https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-points-usage-examples.html).

External Locations reference access point ARNs as the bucket component of the URI, with the affiliate prefix as the key path. The per-affiliate, per-catalog binding is unchanged.

| Affiliate | External Location Name | External Location Path | Storage Credential |
|---|---|---|---|
| KHP / Canada | `ctl-world-lakehouse-khp-ca` | `s3://arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-khp-ca/khp_ca/` | `databricks-uc-storage-credential-khp-ca` |
| MHI / UK | `ctl-world-lakehouse-mhi-uk` | `s3://arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-mhi-uk/mhi_uk/` | `databricks-uc-storage-credential-mhi-uk` |
| TAI / Ireland | `ctl-world-lakehouse-tai-ie` | `s3://arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-tai-ie/tai_ie/` | `databricks-uc-storage-credential-tai-ie` |
| Aqui Estoy / SA | `ctl-world-lakehouse-aqui-sa` | `s3://arn:aws:s3:eu-central-1:ACCOUNT:accesspoint/ap-ctl-world-aqui-sa/aqui_sa/` | `databricks-uc-storage-credential-aqui-sa` |

1. Each External Location is bound to its affiliate catalog only — unchanged from the four-bucket design.
2. No DBFS mounts. All storage access via Unity Catalog External Locations or managed storage.

### Performance

> **Note on request-rate figures:** The numbers below reflect AWS S3 documentation guidance at the time of writing and are not hard SLAs. Verify current limits before capacity planning. See [AWS S3: Performance Guidelines for Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/optimizing-performance.html).

S3 partitions request capacity by prefix independently — affiliate prefixes do not compete with each other for throughput. AWS documentation currently cites a baseline of ~3,500 PUT/COPY/DELETE req/sec and ~5,500 GET/HEAD req/sec per prefix before S3 automatically scales further. KHP ingestion at peak load does not affect MHI read throughput.

Key naming within each prefix follows `{affiliate}/{schema}/{table}/year=X/month=Y/day=Z/part-NNNN.parquet`. The date and part-file variation distributes writes across S3 partitions naturally — no prefix randomization needed at the volumes this pipeline operates at. S3 auto-scales prefix partitioning under sustained load; the AWS SDK's built-in 503 retry handles the brief ramp-up window.

Databricks Autoloader and Delta Lake use parallel file listing and multi-threaded reads that align with this prefix structure without modification.

### Cost Controls

**Lifecycle policies (per prefix)**

| Prefix | Day 0 | Day 30 | Day 90 | Day 365 |
|---|---|---|---|---|
| `{affiliate}/bronze/` | Standard | Standard-IA | Glacier Instant Retrieval | Expire (unless legal hold active) |
| `{affiliate}/silver/` | Intelligent-Tiering | — | — | — |
| `{affiliate}/gold/` | Standard | — | — | — |
| `{affiliate}/_system/` | Standard | Standard-IA | — | — |

1. Bronze is write-once CDC. Standard-IA after 30 days (access drops to near zero post-transformation); Glacier Instant Retrieval after 90 (occasional reprocessing). Expire at 365 days unless a VRD or legal hold blocks deletion.
2. Silver and Gold are actively queried. Intelligent-Tiering on Silver auto-moves objects between Frequent and Infrequent tiers without manual tuning — lowest-risk choice for unpredictable analytics access patterns.
3. All lifecycle rules include `ObjectSizeGreaterThan: 128000` to exclude Delta transaction log files and small metadata objects from transitions — these are cheap to store at Standard and expensive to transition relative to their size.

**Cost allocation tagging**

Objects are tagged at write time for per-affiliate attribution in AWS Cost Explorer and the Cost and Usage Report (CUR):

| Tag | Example value |
|---|---|
| `affiliate` | `khp_ca` |
| `schema` | `bronze` |
| `env` | `world` |
| `team` | `data-platform` |
| `ManagedBy` | `terraform` |

Tags must be activated in the AWS Billing console as cost allocation tags before they appear in Cost Explorer — applying a tag alone does not activate it for billing reports.

**Observability**

1. **S3 Storage Lens** — enabled account-wide with prefix-level breakdowns. Provides per-affiliate storage volume, request counts, and storage class distribution without per-affiliate bucket overhead.
2. **S3 Inventory** — weekly CSV report delivered to `ctl_world_platform` catalog, queryable via Athena. Use to identify large Standard-class objects not accessed in > 30 days as input to lifecycle rule tuning.
3. **S3 Storage Class Analysis** — run per-affiliate prefix over 30+ days before applying any lifecycle transition timing changes. Validates assumptions before committing to transition schedules.

---

## Regional Deployment

The five deployments are consolidated into two Databricks workspaces:

| Deployment | Workspace Region | Regulation |
|---|---|---|
| CTL / US | `us-east-1` | US (no federal data residency law) |
| KHP / Canada | `eu-central-1` | PIPEDA ⚠️ Data in EU — permitted with contractual safeguards |
| Aqui Estoy / SA | `eu-central-1` | LGPD ⚠️ EU hosting generally adequate — confirm with legal |
| TAI / Ireland | `eu-central-1` | EU GDPR ✅ Data stays in EU end-to-end |
| MHI / UK | `eu-central-1` | UK GDPR ⚠️ UK→EU adequacy decision in place |

### World Workspace Deployment

All three World stack components are co-located in `eu-central-1`:

```
World Stack — eu-central-1
─────────────────────────────────────────
chimera-world     (PostgreSQL, eu-central-1)
RedPanda World    (BYOC,       eu-central-1)
Databricks World  (Workspace,  eu-central-1)
─────────────────────────────────────────

Databricks Account (single, global — shared with US stack)
│
└── Workspace: ctl-dbx-world  (eu-central-1)
    └── metastore: ctl-meta-world
        ├── catalog: ctl_world_khp_ca
        ├── catalog: ctl_world_mhi_uk
        ├── catalog: ctl_world_tai_ie
        └── catalog: ctl_world_aqui_sa
```

*(The US stack has its own separate Databricks workspace in `us-east-1` under the same account — not shown here.)*

1. All three World stack components in one region — no cross-region transit within the World stack.
2. All 4 affiliates in one `eu-central-1` workspace — operationally simpler than four regional workspaces.
3. Affiliate catalogs share one metastore but are fully isolated from each other — no affiliate has `USE CATALOG` on another affiliate's catalog.
4. Single Sign-On (SSO), audit logs, and account-level SCIM managed centrally across US and World workspaces.

### Chimera PostgreSQL Data Residency

Chimera operates two PostgreSQL instances:

| Chimera Instance | Region | Serves |
|---|---|---|
| `chimera-world` | `eu-central-1` | KHP/Canada, MHI/UK, TAI/Ireland, Aqui Estoy/SA |
| `chimera-us` | `us-east-1` | CTL/US only *(out of scope)* |

`chimera-world` in `eu-central-1` means EU affiliate data (TAI/IE, MHI/UK) stays within the EU at the OLTP layer ✅. KHP/Canada and Aqui Estoy/SA data is hosted in `eu-central-1` — outside their home jurisdictions at the OLTP layer, but this is the pre-existing Chimera architecture.

### Data Residency Assessment: World Lakehouse in eu-central-1

With the entire World stack in `eu-central-1`, the data residency posture is significantly improved. EU affiliate data never leaves the EU at any layer.

| Affiliate | Risk | Detail |
|---|---|---|
| TAI / Ireland | ✅ Fully resolved | EU data stays in EU end-to-end: Chimera OLTP → RedPanda → lakehouse, all in `eu-central-1`. No international transfer. |
| MHI / UK | ⚠️ Low — confirm adequacy | UK→EU transfer under the UK-EU adequacy decision. This is a well-established transfer route — substantially lower risk than UK→Canada. Confirm adequacy decision remains in force. |
| KHP / Canada | ⚠️ Low — confirm safeguards | Data hosted in EU rather than Canada. PIPEDA does not require data to stay in Canada — it requires adequate protection. EU's GDPR framework easily satisfies this. Standard contractual safeguards recommended. |
| Aqui Estoy / SA | ⚠️ Low-medium — confirm | LGPD permits transfers to countries with adequate protection. EU is generally considered strong. Legal confirmation recommended before go-live. |

**Recommendation:** Legal review is still required for MHI/UK, KHP/Canada, and Aqui Estoy/SA — but all three are now routine international transfer confirmations rather than high-risk exceptions. TAI/Ireland requires no legal sign-off for data residency.

### Data Residency: World RedPanda Cluster (in-transit)

With RedPanda World in `eu-central-1`, EU affiliate data (TAI/IE, MHI/UK) never leaves the EU in transit. For KHP/Canada and Aqui Estoy/SA, MySQL data travels from its regional home into `eu-central-1` — a cross-border hop, but acceptable under Personal Information Protection and Electronic Documents Act (PIPEDA) / Lei Geral de Proteção de Dados (LGPD) given the EU's strong data protection framework.

1. RedPanda BYOC means all data transits through CTL's own Virtual Private Cloud (VPC)
2. Data is encrypted in-flight
3. Kafka ACLs ensure no affiliate can read another's data in transit
4. RedPanda is a transient buffer, not a store of record

### ⚠️ Operational Risk: World Cluster as Single Point of Failure

An outage, bad connector config, or Bloblang routing bug on the World cluster affects all 4 affiliates simultaneously. Mitigations:
1. RedPanda BYOC provides a 99.99% uptime Service Level Agreement (SLA)
2. Dead-letter queues (`chimera.dlq.*`) and Bronze validation catch routing failures before data corruption
3. Connector configs should be version-controlled and deployed via Terraform/Infrastructure-as-Code (IaC)
4. Consider separate connector instances per affiliate (4 `mysql_cdc` + 4 `postgres_cdc` connectors) rather than shared connectors, to limit the blast radius of a single connector failure

---

## Compute Isolation

| Resource | Design |
|---|---|
| Cluster policies | One policy per affiliate — enforces max DBU, instance type, auto-termination |
| Pipeline compute | Dedicated job clusters per DLT pipeline — not shared interactive clusters |
| Interactive clusters | If affiliate analysts require access, scoped to their own cluster policy |
| Cost tags | All clusters tagged: `affiliate={affiliate_id}`, `env=prod`, `team=data-platform` |
| Cost attribution | Tags flow into DBX system tables and AWS Cost Explorer for per-affiliate reporting |

---

## Naming Conventions

| Resource | Pattern | Example |
|---|---|---|
| Workspace (Databricks) | `ctl-{stack}` (hyphens) | `ctl-world`, `ctl-dev` |
| Workspace name prefix | `ctl_{stack}` (underscores; derived via `replace("-","_")`) | `ctl_world` |
| Catalogs | `{workspace_prefix}_{affiliate}` | `ctl_world_khp_ca`, `ctl_world_tai_ie` |
| Schemas | `bronze`, `silver`, `gold`, `_system` | — |
| Bronze table prefix (PlatformDB) | `platformdb_{table}` | `platformdb_conversations` |
| Bronze table prefix (Chimera) | `chimera_{table}` | `chimera_messages` |
| RedPanda topics (PlatformDB) | `{affiliate}.platformdb.{table}` | `khp_ca.platformdb.conversations` |
| RedPanda topics (Chimera) | `{affiliate}.chimera.{table}` | `mhi_uk.chimera.messages` |
| RedPanda dead-letter | `chimera.dlq.unknown_tenant` | — |
| RedPanda connectors (MySQL) | `mysql-cdc-{affiliate}` | `mysql-cdc-khp-ca`, `mysql-cdc-tai-ie` |
| RedPanda connectors (Chimera) | `postgres-cdc-chimera-world` | Single connector for all 4 World affiliates |
| Service Principals | `{workspace_name}-{function}-{affiliate}` | `ctl-world-ingest-khp-ca` |
| PAT group | `{workspace_name}-{region}-can-use-pat` | `ctl-world-eu-central-1-can-use-pat` |
| Groups | `grp-{role}-{affiliate}` | `grp-analyst-mhi-uk` |
| UC Storage Credentials (per affiliate) | `databricks-uc-storage-credential-{affiliate}` | `databricks-uc-storage-credential-khp-ca` |
| UC Storage Credentials (shared service) | `{service}-{stack}-ctl-{stack}-read` | `redpanda-world-ctl-world-read` |
| External Locations (per affiliate) | `ctl-{stack}-lakehouse-{affiliate}` | `ctl-world-lakehouse-khp-ca`, `ctl-world-lakehouse-tai-ie` |
| External Locations (shared service) | `{service}-{purpose}-ctl-{stack}` | `redpanda-ingest-raw-ctl-world` |
| IAM Roles (UC storage cred) | `databricks-uc-storage-credential-{affiliate}` | `databricks-uc-storage-credential-khp-ca` |
| S3 Bucket (lakehouse) | `ctl-world-{region}-lakehouse` | `ctl-world-eu-central-1-lakehouse` |
| S3 Bucket (ingest) | `ctl-world-{region}-ingest` | `ctl-world-eu-central-1-ingest` |
| S3 Bucket prefix (affiliate) | `{affiliate}/` | `khp_ca/`, `mhi_uk/` |
| S3 Access Points (lakehouse) | `ap-ctl-world-{affiliate}` | `ap-ctl-world-khp-ca`, `ap-ctl-world-tai-ie` |
| S3 Access Points (ingest) | `ap-ctl-world-ingest-{affiliate}` | `ap-ctl-world-ingest-khp-ca`, `ap-ctl-world-ingest-tai-ie` |
| KMS Keys | `ctl-world-{affiliate}-lakehouse-key` | `ctl-world-khp-ca-lakehouse-key` |
| Cluster tags | `affiliate={affiliate}` | `affiliate=aqui_sa` |
| Common tags | `Environment`, `Project`, `ManagedBy=terraform` | — |

---

## Terraform Module Structure

```
terraform/
├── modules/
│   ├── databricks/
│   │   ├── catalog/                # Creates catalogs; naming: {workspace_prefix}_{affiliate}
│   │   ├── schema/                 # Creates schemas within a catalog
│   │   ├── service-principal/      # SP + OBO token; naming: {workspace_name}-{function}-{affiliate}
│   │   ├── storage-credential/     # Unity Catalog storage credential (IAM role ARN)
│   │   ├── external-location/      # Unity Catalog external location (S3 path)
│   │   ├── affiliate-cluster-policy/  # Cluster policy per affiliate
│   │   └── affiliate-dlt-pipeline/ # Parameterized DLT pipeline (php + chimera tracks)
│   ├── iam/
│   │   └── role/                   # IAM role with trust policy + inline policies
│   └── storage/
│       ├── bucket/                 # Single shared S3 bucket: versioning, KMS default encryption, Block Public Access, bucket policy (access point delegation enforce)
│       ├── access-point/           # Per-affiliate S3 Access Point + access point policy scoped to {affiliate}/* prefix
│       └── lifecycle/              # Per-prefix lifecycle rules: bronze → Standard-IA → Glacier, silver → Intelligent-Tiering
│
├── accounts/
│   └── ctl-databricks/
│       ├── ctl-world/              # World workspace config (eu-central-1)
│       │   ├── main.tf             # Calls catalog, service-principal, external-location modules
│       │   ├── locals.tf           # workspace_name = "ctl-world", workspace_name_prefix = "ctl_world"
│       │   ├── unity_catalog.tf    # Per-affiliate catalogs: ctl_world_{affiliate}
│       │   └── service-principal.tf
│       └── shared-infrastructure/  # IAM roles for UC storage credentials (shared across workspaces)
│
└── shared-storage/                 # Both shared buckets (ingest + lakehouse) + per-affiliate access points + KMS keys
    ├── lakehouse.tf                # Calls storage/bucket once for lakehouse; calls storage/access-point and iam/role once per affiliate
    ├── lakehouse_lifecycle.tf      # Calls storage/lifecycle once per affiliate prefix (bronze → Standard-IA → Glacier; silver → Intelligent-Tiering)
    ├── ingest.tf                   # Calls storage/bucket once for ingest; calls storage/access-point once per affiliate (reuses same iam/role as lakehouse)
    ├── ingest_lifecycle.tf         # Calls storage/lifecycle for ingest: Standard → expire day 30 per affiliate/source prefix; no storage class transitions
    └── kms.tf                      # Per-affiliate KMS keys shared by both buckets (aligns with PLT-337, PLT-277)
```

**Key Terraform variables for World workspace (`ctl-world`):**

| Variable | Value |
|---|---|
| `workspace_name` | `ctl-world` |
| `workspace_name_prefix` | `ctl_world` (underscores; passed explicitly to avoid hyphens in catalog names) |
| `region` | `eu-central-1` |
| `environment` | `world` |
| `customer` | `ctl` |

**Catalog resource pattern** (from `modules/databricks/catalog/main.tf`):

```hcl
name = "${local.catalog_workspace_name}_${each.key}"
# e.g. workspace_name_prefix = "ctl_world", key = "khp_ca" → "ctl_world_khp_ca"
isolation_mode = "ISOLATED"
```

**Service principal resource pattern** (from `modules/databricks/service-principal/main.tf`):

```hcl
display_name = "${var.workspace_name}-${var.service_display_name}"
# e.g. workspace_name = "ctl-world", service = "ingest-khp-ca" → "ctl-world-ingest-khp-ca"
```

---

## VRD & Data Retention Overlay

| Affiliate | Regulation | Notes |
|---|---|---|
| KHP / Canada | PIPEDA | Right of access and correction; explicit consent framework |
| MHI / UK | UK GDPR | Right to erasure applies |
| TAI / Ireland | EU GDPR | Article 17 right to erasure, DPC oversight |
| Aqui Estoy / SA | LGPD | Similar to GDPR, ANPD oversight |

1. VRD deletion jobs run per-affiliate on independent schedules.
2. Chimera VRD deletions must target only the correct LIST partition — the `tenant_id` filter is mandatory on all deletion queries.
3. PrivateAI scrubbing at Silver is a prerequisite to any affiliate-facing data access.
4. Deletion confirmations are written to `ctl_world_{affiliate}._system` and are auditable.

> **Open question:** What are the agreed retention windows per affiliate/region?

---

## Open Questions for Review

1. **Chimera `tenant_id` values** — What are the exact LIST partition key values in `chimera-world` for each affiliate? Required for the single Bloblang routing map and Bronze validation rules.
2. ~~**`chimera-world` region**~~ — Confirmed: `eu-central-1`. EU affiliate (TAI/IE, MHI/UK) data stays in EU at the OLTP layer ✅.
3. **Legal sign-off: MHI/UK** — UK→EU adequacy decision must be confirmed as current. Routine confirmation, not a blocker in practice, but should be documented.
   **TAI/Ireland** — No legal sign-off required for data residency ✅.
4. **Legal sign-off: Aqui Estoy/SA LGPD** — LGPD international transfer compliance for `eu-central-1` must be confirmed before Aqui Estoy is onboarded.
5. **Retention windows** — What is the agreed max retention period per affiliate/region?
6. **Affiliate analyst access** — Do affiliates get direct Databricks access (gold/silver read), or do they consume via API or BI tool only?
7. **Separate connector instances** — `postgres-cdc-chimera-world` is a single connector serving all 4 affiliates. A misconfiguration affects all 4 simultaneously. Should this be split into per-affiliate connectors with `tenant_id` filters to reduce blast radius? (more ops overhead, but better isolation at the connector layer)
8. **Sandbox/dev catalogs** — Do affiliates need dev/staging catalog environments for the initial build?

---

## References

- [RedPanda Connect: postgres_cdc](https://docs.redpanda.com/redpanda-connect/components/inputs/postgres_cdc/)
- [RedPanda Connect: mysql_cdc](https://docs.redpanda.com/redpanda-connect/components/inputs/mysql_cdc/)
- [RedPanda BYOC Architecture](https://docs.redpanda.com/redpanda-cloud/get-started/cluster-types/byoc/)
- [Databricks Unity Catalog Best Practices](https://docs.databricks.com/en/data-governance/unity-catalog/best-practices.html)
- [Databricks: Create an external location](https://docs.databricks.com/en/connect/unity-catalog/external-locations.html)
- [AWS: Use access points with compatible Amazon S3 operations](https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-points-usage-examples.html)
- [AWS S3: Performance Guidelines for Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/optimizing-performance.html)
- [Functional Workspace Organization on Databricks](https://www.databricks.com/blog/2022/03/10/functional-workspace-organization-on-databricks.html)
- CTL Platform: PLT-337, PLT-277 (per-affiliate KMS key implementation)
- CTL Platform: PLT-208, PLT-240 (Kinesis event bus + CloudEvents — retained for app-layer events, superseded by RedPanda Connect for DB CDC)
- CTL Data: DATA-1868 (RedPanda/Chimera CDC launch for us-primary — reference implementation)
