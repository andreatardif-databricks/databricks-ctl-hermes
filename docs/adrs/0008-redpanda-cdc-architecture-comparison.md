---
id: 9
title: "Architecture Comparison: 2-Cluster vs 3-Cluster Redpanda CDC"
description: "Side-by-side comparison of ADR-0006 (Shared Preprod Cluster) and ADR-0008 (Per-Environment Clusters) to support decision-making"
status: TBD
author: Mike Chen
tags:
  - "redpanda"
  - "multi-account"
  - "comparison"
---

# Architecture Comparison: 2-Cluster vs 3-Cluster Redpanda CDC

## Purpose

This document provides a side-by-side comparison of two proposed architectures for streaming CDC events from Chimera PostgreSQL databases to S3. The goal is to present both approaches clearly so stakeholders can make an informed decision.

- **Option A** — ADR-0006: Shared Preprod Cluster (2 clusters)
- **Option B** — ADR-0008: Per-Environment Clusters with Cross-Account CDC (3 clusters)

---

## Architecture Diagrams

### Option A — Shared Preprod Cluster (2 Clusters)

```
┌─────────────────────────────────────────────────────────────────┐
│  preprod Account                                                │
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
│  prod Account                                                   │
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

  Clusters: 2  |  Cross-account access: None  |  AWS accounts used: 2
```

### Option B — Per-Environment Clusters with Cross-Account CDC (3 Clusters)

```
┌─────────────────────────────────────────────────────────────────┐
│  preprod Account                                                │
│                                                                 │
│   ┌──────────────┐     ┌─────────────────────┐                  │
│   │ chimera-dev  │────▶│  Redpanda Dev       │                  │
│   └──────────────┘     │  Cluster (BYOC)     │                  │
│                        └──────────┬──────────┘                  │
│   ┌──────────────┐                │                             │
│   │chimera-stage │           ┌────▼────┐                        │
│   └──────┬───────┘           │ S3 dev  │                        │
│          │                   └─────────┘                        │
└──────────┼──────────────────────────────────────────────────────┘
           │ cross-account read (CDC)
           │
┌──────────┼──────────────────────────────────────────────────────┐
│  us-stage│Account                                               │
│          │                                                      │
│   ┌──────▼────────┐     ┌───────────────┐                       │
│   │  Redpanda     │────▶│  S3 stage     │                       │
│   │  Stage Cluster│     └───────────────┘                       │
│   │  (BYOC)       │                                             │
│   └───────────────┘                                             │
└─────────────────────────────────────────────────────────────────┘


┌─────────────────────────────────────────────────────────────────┐
│  prod Account                                                   │
│                                                                 │
│   ┌──────────────┐     ┌─────────────────────┐                  │
│   │ chimera-prod │────▶│  Redpanda Prod      │                  │
│   └──────────────┘     │  Cluster (BYOC)     │                  │
│                        └──────────┬──────────┘                  │
│                                   │                             │
│                             ┌─────▼─────┐                       │
│                             │  S3 prod  │                       │
│                             └───────────┘                       │
└─────────────────────────────────────────────────────────────────┘

  Clusters: 3  |  Cross-account access: 1 (us-stage → preprod)  |  AWS accounts used: 3
```

---

## Side-by-Side Comparison

| Dimension | Option A — Shared Preprod (2 Clusters) | Option B — Per-Environment (3 Clusters) |
|---|---|---|
| **Redpanda clusters** | 2 (preprod shared, prod) | 3 (dev, stage, prod) |
| **AWS accounts used** | 2 (preprod, prod) | 3 (preprod, us-stage, prod) |
| **Cross-account access** | None | 1 path: us-stage reads chimera-stage from preprod |
| **Dev CDC path** | chimera-dev → preprod cluster → S3 dev (local) | chimera-dev → dev cluster → S3 dev (local) |
| **Stage CDC path** | chimera-stage → preprod cluster → S3 stage (local) | chimera-stage → cross-account → stage cluster → S3 stage |
| **Prod CDC path** | chimera-prod → prod cluster → S3 prod (local) | chimera-prod → prod cluster → S3 prod (local) |
| **Dev/stage isolation** | Shared cluster (logical separation via topics/prefixes) | Fully separate clusters |
| **Prod isolation** | Fully separate cluster | Fully separate cluster |
| **Network complexity** | VPC Peering within each account only | VPC Peering within accounts + cross-account VPC Peering/PrivateLink for us-stage → preprod |
| **IAM complexity** | No cross-account roles needed | Cross-account IAM role for us-stage → preprod CDC read |
| **Terraform scope** | 2 account provider configs | 3 account provider configs |
| **Blast radius (dev issue)** | Could affect stage (shared cluster) | Dev-only impact |
| **Blast radius (stage issue)** | Could affect dev (shared cluster) | Stage-only impact |

---

## Cost Comparison

| Cost Item | Option A (2 Clusters) | Option B (3 Clusters) | Delta |
|---|---|---|---|
| **Redpanda cluster base cost** | ~$600/mo (2 x $300) | ~$900/mo (3 x $300) | +$300/mo |
| **Cross-account data transfer** | $0 | Minimal (CDC reads from preprod to us-stage) | +small |
| **VPC Peering / PrivateLink** | Within-account only | Within-account + 1 cross-account link | +small |
| **Operational overhead** | 2 clusters to monitor/maintain | 3 clusters to monitor/maintain | +33% ops effort |
| **Estimated annual total delta** | — | — | **~$3,600–$4,800/yr more** |

> **Note**: Cross-account data transfer cost depends on volume. For CDC workloads the incremental transfer cost is typically small relative to cluster base costs.

---

## Pros and Cons

### Option A — Shared Preprod Cluster (2 Clusters)

| | Details |
|---|---|
| **Pro** | Lower base cost — only 2 clusters ($600/mo vs $900/mo) |
| **Pro** | Simpler networking — no cross-account VPC Peering or PrivateLink needed |
| **Pro** | Simpler IAM — no cross-account assume-role required |
| **Pro** | Fewer moving parts — 2 clusters, 2 accounts, less Terraform to manage |
| **Pro** | Faster initial setup — fewer infrastructure components to provision |
| **Con** | Dev and stage share a cluster — a misconfiguration or resource spike in dev can impact stage |
| **Con** | Dev and stage blast radius is shared — cluster-level failures affect both environments |
| **Con** | Logical separation only between dev/stage (topic naming, S3 prefixes) — no physical boundary |
| **Con** | Stage resources live in preprod account — less organizational separation |

### Option B — Per-Environment Clusters (3 Clusters)

| | Details |
|---|---|
| **Pro** | Full environment isolation — each env has its own cluster, no shared resource risk |
| **Pro** | Independent scaling — dev, stage, and prod clusters can be sized independently |
| **Pro** | Strongest blast radius containment — failure in any one cluster has zero impact on others |
| **Pro** | Clear cost attribution per environment (each account owns its cluster + S3) |
| **Pro** | Stage has its own account (us-stage) — matches org pattern of per-env accounts |
| **Pro** | Stage operational independence — stage cluster and S3 all in us-stage |
| **Con** | Higher base cost — 3 clusters at ~$900/mo (+$300/mo over Option A) |
| **Con** | Cross-account complexity — IAM roles + VPC Peering/PrivateLink for us-stage → preprod |
| **Con** | More infrastructure to maintain — 3 clusters, 3 Terraform provider configs |
| **Con** | Configuration drift risk across 3 clusters (vs 2) |
| **Con** | Cross-account networking adds a dependency — if peering breaks, stage CDC stops |

---

## Risk Matrix

| Risk | Option A Impact | Option B Impact |
|---|---|---|
| Dev resource spike affects stage | **High** — shared cluster | **None** — separate clusters |
| Stage cluster failure affects dev | **High** — shared cluster | **None** — separate clusters |
| Cross-account network failure | **N/A** — no cross-account | **Medium** — stage CDC stops, dev and prod unaffected |
| Cross-account IAM misconfiguration | **N/A** — no cross-account | **Medium** — stage CDC stops |
| Configuration drift between envs | **Lower** — 2 clusters to sync | **Higher** — 3 clusters to sync |
| Prod data leakage to non-prod | **None** — prod fully isolated | **None** — prod fully isolated |
| Operational incident response | Simpler — fewer components | More components to investigate |

---

## Key Questions for Decision

1. **How important is dev/stage isolation?** If dev experiments frequently cause resource spikes or instability, Option B eliminates that risk. If dev/stage workloads are light and stable, the shared cluster in Option A may be sufficient.

2. **Does the org already have a us-stage AWS account?** If yes, Option B aligns with the existing account structure. If not, standing up a new account adds setup effort.

3. **Is $300/mo additional cost justified?** The delta is ~$3,600–$4,800/yr. Weigh this against the operational cost of a stage outage caused by a dev issue.

4. **How comfortable is the team with cross-account IAM and networking?** Option B requires cross-account IAM roles and VPC Peering/PrivateLink. If the team has limited experience here, this adds learning curve and risk.

5. **What is the growth trajectory?** If stage workloads will grow significantly, having a dedicated cluster (Option B) provides headroom without impacting dev.
