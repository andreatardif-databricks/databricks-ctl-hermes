---
id: 9
title: "Architecture: Multi-Region Redpanda CDC"
description: "Shared Preprod Cluster architecture for streaming CDC events from Chimera PostgreSQL to S3 across us-east-1 and eu-west-2"
status: TBD
author: Mike Chen
tags:
  - "redpanda"
  - "multi-account"
---

# Architecture: Multi-Region Redpanda CDC

## Purpose

This document describes the proposed architecture for streaming CDC events from Chimera PostgreSQL databases to S3 using a shared preprod Redpanda cluster approach, deployed across two regions.

- **Regions** — us-east-1 and eu-west-2
- **Per region** — Shared Preprod Cluster (2 clusters per region, 4 total)

---

## Architecture Diagram

### us-east-1

```
┌─────────────────────────────────────────────────────────────────┐
│  preprod Account (us-east-1)                                    │
│                                                                 │
│   ┌──────────────┐     ┌─────────────────────┐                  │
│   │ chimera-dev  │────▶│                     │                  │
│   └──────────────┘     │  Redpanda Cluster   │                  │
│                        │  (BYOC) — shared    │                  │
│   ┌──────────────┐     │  dev + stage        │                  │
│   │chimera-stage │────▶│                     │                  │
│   └──────────────┘     └─────────┬───┬───────┘                  │
│                                  │   │                          │
│                            ┌─────▼┐ ┌▼─────┐                    │
│                            │S3    │ │S3    │                    │
│                            │dev   │ │stage │                    │
│                            └──────┘ └──────┘                    │
└─────────────────────────────────────────────────────────────────┘


┌─────────────────────────────────────────────────────────────────┐
│  prod Account (us-east-1)                                       │
│                                                                 │
│   ┌──────────────┐     ┌─────────────────────┐                  │
│   │ chimera-prod │────▶│  Redpanda Cluster   │                  │
│   └──────────────┘     │  (BYOC) — prod      │                  │
│                        └──────────┬──────────┘                  │
│                                   │                             │
│                             ┌─────▼─────┐                       │
│                             │  S3 prod  │                       │
│                             └───────────┘                       │
└─────────────────────────────────────────────────────────────────┘
```

### eu-west-2

```
┌─────────────────────────────────────────────────────────────────┐
│  preprod Account (eu-west-2)                                    │
│                                                                 │
│   ┌──────────────┐     ┌─────────────────────┐                  │
│   │ chimera-dev  │────▶│                     │                  │
│   └──────────────┘     │  Redpanda Cluster   │                  │
│                        │  (BYOC) — shared    │                  │
│   ┌──────────────┐     │  dev + stage        │                  │
│   │chimera-stage │────▶│                     │                  │
│   └──────────────┘     └─────────┬───┬───────┘                  │
│                                  │   │                          │
│                            ┌─────▼┐ ┌▼─────┐                    │
│                            │S3    │ │S3    │                    │
│                            │dev   │ │stage │                    │
│                            └──────┘ └──────┘                    │
└─────────────────────────────────────────────────────────────────┘


┌─────────────────────────────────────────────────────────────────┐
│  prod Account (eu-west-2)                                       │
│                                                                 │
│   ┌──────────────┐     ┌─────────────────────┐                  │
│   │ chimera-prod │────▶│  Redpanda Cluster   │                  │
│   └──────────────┘     │  (BYOC) — prod      │                  │
│                        └──────────┬──────────┘                  │
│                                   │                             │
│                             ┌─────▼─────┐                       │
│                             │  S3 prod  │                       │
│                             └───────────┘                       │
└─────────────────────────────────────────────────────────────────┘
```

```
  Clusters: 4  |  Cross-account access: None  |  AWS accounts used: 2 (per region)
  Regions: us-east-1, eu-west-2  |  Architecture per region: identical
```

---

## Implementation Plan (us-east-1 preprod)

| Step | Ticket | Description | Status |
|------|--------|-------------|--------|
| 1 | [DATA-1753](https://crisistextline.atlassian.net/browse/DATA-1753) | AWS Secrets Manager Secret for Redpanda API Credentials - preprod | TBD |
| 2 | [DATA-1755](https://crisistextline.atlassian.net/browse/DATA-1755) | Create S3 buckets for dev & stage in preprod account | TBD |
| 3 | [DATA-1765](https://crisistextline.atlassian.net/browse/DATA-1765) | Create Spacelift stacks for dev/stage | TBD |
| 4 | [DATA-1667](https://crisistextline.atlassian.net/browse/DATA-1667) | Terraforming Redpanda - preprod - shared-infra (Create RP resource/cluster/network in AWS preprod) | TBD |
| 5 | [DATA-1766](https://crisistextline.atlassian.net/browse/DATA-1766) | Terraforming Redpanda - preprod - dev & stage (Create CDC pipeline for dev & stage in AWS preprod) | TBD |

> Steps 1-3 can be deployed independently. Step 4 requires Step 1. Step 5 requires Steps 2, 3, and 4.

---

## S3 Naming Convention

**Pattern:** `{project}-{account}-{region}-{workspace}-redpanda-ingest-raw`

| Account | Region | Workspace | S3 Bucket Name |
|---|---|---|---|
| preprod | us-east-1 | ctl-dev | `hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw` |
| preprod | us-east-1 | ctl-stage | `hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw` |
| prod | us-east-1 | ctl-prod | `hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw` |
| preprod | eu-west-2 | ctl-dev | `hermes-preprod-eu-west-2-ctl-dev-redpanda-ingest-raw` |
| preprod | eu-west-2 | ctl-stage | `hermes-preprod-eu-west-2-ctl-stage-redpanda-ingest-raw` |
| prod | eu-west-2 | ctl-prod | `hermes-prod-eu-west-2-ctl-prod-redpanda-ingest-raw` |

---

## Summary

| Dimension | Details |
|---|---|
| **Redpanda clusters** | 4 (2 per region: preprod shared + prod) |
| **Regions** | us-east-1, eu-west-2 |
| **AWS accounts used** | 2 per region (preprod, prod) |
| **Cross-account access** | None |
| **Dev CDC path** | chimera-dev → preprod cluster → S3 dev (local, per region) |
| **Stage CDC path** | chimera-stage → preprod cluster → S3 stage (local, per region) |
| **Prod CDC path** | chimera-prod → prod cluster → S3 prod (local, per region) |
| **Dev/stage isolation** | Shared cluster with separately configured pipelines (distinct topics, connectors, and S3 destinations per environment) |
| **Prod isolation** | Fully separate cluster |
| **Network complexity** | VPC Peering within each account only, no cross-region traffic |
| **IAM complexity** | No cross-account roles needed |
| **Terraform scope** | 2 account provider configs per region |

---

## Cost Estimate

| Cost Item | Estimate |
|---|---|
| **Redpanda cluster base cost** | ~$1,200/mo (4 x $300) |
| **Cross-account data transfer** | $0 |
| **Cross-region data transfer** | $0 (no cross-region traffic) |
| **VPC Peering / PrivateLink** | Within-account only |
| **Operational overhead** | 4 clusters to monitor/maintain (2 per region) |

---

## Pros and Cons

| | Details |
|---|---|
| **Pro** | Lower base cost per region — 2 clusters per region ($600/mo per region, $1,200/mo total) |
| **Pro** | Simpler networking — no cross-account VPC Peering or PrivateLink needed |
| **Pro** | Simpler IAM — no cross-account assume-role required |
| **Pro** | Fewer moving parts per region — 2 clusters, 2 accounts per region, less Terraform to manage |
| **Pro** | Faster initial setup — fewer infrastructure components to provision |
| **Con** | Dev and stage share a cluster — a misconfiguration or resource spike in dev can impact stage |
| **Con** | Dev and stage blast radius is shared — cluster-level failures affect both environments |
| **Con** | Logical separation only between dev/stage (topic naming, S3 prefixes) — no physical boundary |
| **Con** | Stage resources live in preprod account — less organizational separation |

---

## Risk Matrix

| Risk | Impact |
|---|---|
| Dev resource spike affects stage | **High** — shared cluster |
| Stage cluster failure affects dev | **High** — shared cluster |
| Configuration drift between envs | **Moderate** — 4 clusters to sync (2 per region) |
| Prod data leakage to non-prod | **None** — prod fully isolated |
| Operational incident response | Simpler — fewer components |
