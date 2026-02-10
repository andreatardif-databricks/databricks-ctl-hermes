---
id: 6
title: "Multi-Account Redpanda CDC Architecture for Environment Isolation"
description: "Deploy preprod and prod Redpanda clusters in separate AWS accounts to isolate CDC pipelines and maintain security boundaries"
status: TBD
author: Mike Chen
tags:
  - "redpanda"
  - "multi-account"
---

# Multi-Account Redpanda CDC Architecture for Environment Isolation

## Context and Problem Statement

We need to stream Change Data Capture (CDC) events from Chimera PostgreSQL databases across multiple environments (dev, stage, prod) to S3 for downstream analytics. The challenge is designing a secure, scalable, and operationally manageable architecture that:
- Maintains strict environment isolation (dev, stage, prod)
- Streams data from databases in different AWS accounts to corresponding S3 buckets
- Follows AWS multi-account security best practices
- Minimizes cross-account complexity and blast radius

## Decision Drivers

- **Security & Compliance**: Must maintain strict environment isolation to prevent accidental data leakage between dev/stage/prod
- **Blast Radius Containment**: Infrastructure failures or misconfigurations should not impact production environments
- **Operational Simplicity**: Minimize cross-account IAM complexity and network routing
- **Cost Efficiency**: Avoid unnecessary data transfer costs across AWS accounts
- **Scalability**: Architecture should support adding new environments or data sources
- **Auditability**: Clear data lineage from source database → Redpanda → S3

## Considered Options

1. **Single Shared Redpanda Cluster** (centralized in one account, all environments)
2. **Multi-Account Redpanda Clusters** (preprod cluster for dev+stage, separate prod cluster)
3. **Fully Isolated Clusters** (three separate clusters: dev, stage, prod)

## Decision Outcome

Chosen option: **"Multi-Account Redpanda Clusters (Option 2)"**, because it provides the strongest environment isolation, simplest security model, and clearest operational boundaries while avoiding cross-account data routing complexity.

### Architecture Overview

```
┌────────────────────────────────────────────────────────────┐
│ preprod Account                                            │
│                                                            │
│  ┌──────────────┐    ┌────────────────┐                    │
│  │ chimera-dev  │───▶│                │                    │
│  └──────────────┘    │   Redpanda     │                    │
│                      │    Cluster     │                    │
│  ┌──────────────┐    │   (BYOC)       │                    │
│  │chimera-stage │───▶│                │                    │
│  └──────────────┘    └────────┬───┬───┘                    │
│                               │   │                        │
│                          ┌────▼┐ ┌▼────┐                   │
│                          │S3   │ │S3   │                   │
│                          │dev  │ │stage│                   │
│                          └─────┘ └─────┘                   │
└────────────────────────────────────────────────────────────┘


┌────────────────────────────────────────────────────────────┐
│ prod Account                                               │
│                                                            │
│  ┌──────────────┐                                          │
│  │ chimera-prod │───▶┌───────────────┐                     │
│  └──────────────┘    │   Redpanda    │                     │
│                      │   Cluster     │                     │
│                      │   (BYOC)      │                     │
│                      └───────┬───────┘                     │
│                              │                             │
│                         ┌────▼────┐                        │
│                         │ S3 prod │                        │
│                         └─────────┘                        │
└────────────────────────────────────────────────────────────┘
```

### Deployment Strategy

- **preprod Account**: Single Redpanda cluster captures CDC from chimera-dev and chimera-stage → writes to separate S3 prefixes (dev/, stage/)
- **prod Account**: Dedicated Redpanda cluster captures CDC from chimera-prod → writes to S3 prod bucket
- **Network Connectivity**: VPC Peering or shared VPC enables Redpanda to connect to Chimera databases within the same account

## Consequences

### Good

- ✅ **Complete Environment Isolation**: Production Redpanda cluster is physically isolated from non-production environments
- ✅ **Simplified Security Model**: No need for Redpanda to cross account boundaries or assume complex cross-account roles
- ✅ **Blast Radius Containment**: Failures in dev/stage Redpanda don't affect prod; preprod experiments don't risk prod
- ✅ **Cost Attribution**: Redpanda costs clearly attributed to each environment (preprod vs prod)
- ✅ **Independent Scaling**: Can scale prod cluster independently based on production data volume
- ✅ **Network Simplicity**: Each Redpanda cluster stays within its account, connecting to databases via VPC Peering
- ✅ **Compliance Alignment**: Matches organizational security policies requiring prod/non-prod separation

### Bad

- ❌ **Duplicate Infrastructure**: Need to maintain two Redpanda clusters instead of one (increased operational overhead)
- ❌ **Higher Base Cost**: Two cluster minimums instead of one (~$300/month base cost × 2)
- ❌ **Configuration Drift Risk**: Need to keep preprod and prod configurations in sync manually

## Confirmation

Implementation compliance can be verified by:
1. **Network Isolation Test**: Verify preprod Redpanda cluster cannot reach prod database endpoints
2. **IAM Policy Audit**: Confirm no cross-account assume-role permissions exist for Redpanda service roles
3. **Data Flow Validation**: Trace CDC events from each source database to correct S3 bucket/prefix
4. **Blast Radius Test**: Simulate preprod Redpanda failure and verify no impact to prod data flow
5. **Terraform State**: Confirm Redpanda resources deployed in separate AWS provider configurations (preprod vs prod accounts)

