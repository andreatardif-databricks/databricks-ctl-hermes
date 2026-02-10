---
id: 6
title: "Multi-Account Redpanda CDC Architecture for Environment Isolation"
description: "Deploy separate Redpanda clusters per AWS account to isolate CDC pipelines for dev, stage, and prod environments"
status: TBD
author: Mike Chen
tags:
  - "redpanda"
  - "cdc"
  - "multi-account"
  - "security"
  - "data-isolation"
---

# Multi-Account Redpanda CDC Architecture for Environment Isolation

## Context and Problem Statement

We need to stream Change Data Capture (CDC) events from Chimera PostgreSQL databases across multiple environments (dev, stage, prod) to S3 for downstream analytics and processing by Databricks. The challenge is designing a secure, scalable, and operationally manageable architecture that:
- Maintains strict environment isolation (dev, stage, prod)
- Streams data from databases in different AWS accounts to corresponding S3 buckets
- Enables Databricks workspaces to consume data from appropriate S3 buckets
- Follows AWS multi-account security best practices
- Minimizes cross-account complexity and blast radius

## Decision Drivers

- **Security & Compliance**: Must maintain strict environment isolation to prevent accidental data leakage between dev/stage/prod
- **Blast Radius Containment**: Infrastructure failures or misconfigurations should not impact production environments
- **Operational Simplicity**: Minimize cross-account IAM complexity and network routing
- **Cost Efficiency**: Avoid unnecessary data transfer costs across AWS accounts
- **Scalability**: Architecture should support adding new environments or data sources
- **Auditability**: Clear data lineage from source database → Redpanda → S3 → Databricks
- **Access Control**: Databricks workspaces should only access data from their corresponding environment

## Considered Options

1. **Single Shared Redpanda Cluster** (centralized in one account)
2. **Multi-Account Redpanda Clusters** (one cluster per account, environment-aligned)
3. **Hybrid Approach** (preprod cluster handles dev+stage, separate prod cluster)

## Decision Outcome

Chosen option: **"Multi-Account Redpanda Clusters (Option 2)"**, because it provides the strongest environment isolation, simplest security model, and clearest operational boundaries while avoiding cross-account data routing complexity.

### Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│ preprod Account                                             │
│                                                             │
│  ┌──────────────┐    ┌────────────────┐                   │
│  │ chimera-dev  │───▶│                │                    │
│  └──────────────┘    │   Redpanda     │                    │
│                      │    Cluster     │                    │
│  ┌──────────────┐    │   (BYOC)       │                    │
│  │chimera-stage │───▶│                │                    │
│  └──────────────┘    └────────┬───┬───┘                    │
│                               │   │                         │
│                          ┌────▼┐ ┌▼────┐                   │
│                          │S3   │ │S3   │                   │
│                          │dev  │ │stage│                   │
│                          └──┬──┘ └──┬──┘                   │
└─────────────────────────────┼──────┼──────────────────────┘
                              │      │
         ┌────────────────────┘      └──────────────────┐
         │                                              │
┌────────▼────────────────────┐      ┌─────────────────▼────┐
│ ctl-databricks Account      │      │ us-staging Account   │
│                              │      │                      │
│  ┌──────────┐                │      │  ┌──────────┐       │
│  │ ctl-dev  │◀───reads───────┘      │  │ctl-stage │◀──────┘
│  └──────────┘                       │  └──────────┘       │
│  ┌──────────┐                       │                      │
│  │ ctl-prod │ (no preprod access)   │                      │
│  └──────────┘                       │                      │
└─────────────────────────────────────┘                      │
                                      └──────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│ prod Account                                                │
│                                                             │
│  ┌──────────────┐                                          │
│  │ chimera-prod │───▶┌───────────────┐                     │
│  └──────────────┘    │   Redpanda    │                     │
│                      │   Cluster     │                     │
│                      │   (BYOC)      │                     │
│                      └───────┬───────┘                     │
│                              │                              │
│                         ┌────▼────┐                        │
│                         │ S3 prod │                        │
│                         └────┬────┘                        │
└──────────────────────────────┼─────────────────────────────┘
                               │
                  ┌────────────▼──────────────┐
                  │ ctl-databricks Account    │
                  │                            │
                  │  ┌──────────┐             │
                  │  │ ctl-prod │◀────────────┘
                  │  └──────────┘             │
                  │                            │
                  └────────────────────────────┘
```

### Deployment Strategy

- **preprod Account**: Single Redpanda cluster captures CDC from chimera-dev and chimera-stage → writes to separate S3 prefixes (dev/, stage/)
- **prod Account**: Dedicated Redpanda cluster captures CDC from chimera-prod → writes to S3 prod bucket
- **Transit Gateway**: Enables private network connectivity from Redpanda VPC to Chimera database VPCs
- **Cross-Account S3 Access**: IAM roles with bucket policies allow Databricks to read from S3 in different accounts

## Consequences

### Good

- ✅ **Complete Environment Isolation**: Production Redpanda cluster is physically isolated from non-production environments
- ✅ **Simplified Security Model**: No need for Redpanda to cross account boundaries or assume complex cross-account roles
- ✅ **Blast Radius Containment**: Failures in dev/stage Redpanda don't affect prod; preprod experiments don't risk prod
- ✅ **Cost Attribution**: Redpanda costs clearly attributed to each environment (preprod vs prod)
- ✅ **Independent Scaling**: Can scale prod cluster independently based on production data volume
- ✅ **Network Simplicity**: Each Redpanda cluster stays within its account; only S3 reads cross accounts (standard pattern)
- ✅ **Compliance Alignment**: Matches organizational security policies requiring prod/non-prod separation

### Bad

- ❌ **Duplicate Infrastructure**: Need to maintain two Redpanda clusters instead of one (increased operational overhead)
- ❌ **Higher Base Cost**: Two cluster minimums instead of one (~$300/month base cost × 2)
- ❌ **Configuration Drift Risk**: Need to keep preprod and prod configurations in sync manually
- ❌ **Cross-Account S3 Complexity**: Still requires IAM roles and bucket policies for Databricks to read S3 from different accounts

## Confirmation

Implementation compliance can be verified by:
1. **Network Isolation Test**: Verify preprod Redpanda cluster cannot reach prod database endpoints
2. **IAM Policy Audit**: Confirm no cross-account assume-role permissions exist for Redpanda service roles
3. **Data Flow Validation**: Trace CDC events from each source database to correct S3 bucket/prefix
4. **Blast Radius Test**: Simulate preprod Redpanda failure and verify no impact to prod data flow
5. **Terraform State**: Confirm Redpanda resources deployed in separate AWS provider configurations (preprod vs prod accounts)

## Pros and Cons of the Options

### Option 1: Single Shared Redpanda Cluster

Deploy one Redpanda cluster in a shared services account that handles CDC for all environments.

**Good**
- Lower infrastructure costs (single cluster minimum)
- Centralized operational management
- Simplified monitoring and alerting

**Bad**
- Violates environment isolation principles
- Single point of failure affects all environments
- Complex cross-account IAM policies required
- Production data pipeline shares fate with dev/stage experiments
- Security audit concerns (prod and non-prod mixing)
- Cannot independently scale per environment

**Neutral**
- Could use Redpanda namespaces/topics for logical separation (but not physical isolation)

### Option 2: Multi-Account Redpanda Clusters ✅ **CHOSEN**

Deploy separate Redpanda clusters in preprod and prod accounts.

**Good**
- Complete physical isolation between prod and non-prod
- Blast radius contained within each account
- Simple security model (no cross-account Redpanda permissions)
- Independent scaling and configuration per environment
- Aligns with AWS multi-account best practices
- Clear cost attribution

**Bad**
- Higher base infrastructure costs (duplicate clusters)
- Operational overhead of managing multiple clusters
- Potential configuration drift between environments
- Still need cross-account S3 access (but this is standard/well-understood pattern)

**Neutral**
- Can share preprod cluster between dev and stage environments (acceptable risk tolerance)

### Option 3: Hybrid Approach

Preprod cluster handles dev+stage, dedicated prod cluster, with dev/stage reading from shared S3 buckets.

**Good**
- Balances cost (two clusters) with isolation (prod separate)
- Reduced operational overhead compared to fully separate

**Bad**
- Still requires most of Option 2's infrastructure
- Dev/stage less isolated from each other (acceptable but not ideal)
- Doesn't significantly reduce complexity vs Option 2

**Neutral**
- Similar to Option 2 with slightly merged preprod environments

## More Information

### Implementation Details

- **VPC Configuration**: Each Redpanda cluster deployed in dedicated VPC with private subnets
- **Transit Gateway**: Enables private connectivity to Chimera databases without internet exposure
- **BYOC Mode**: Redpanda Cloud manages software, we control infrastructure (security groups, IAM, VPC)
- **S3 Cross-Account Access**: Databricks assumes IAM roles with read-only access to specific S3 buckets/prefixes

### Related Decisions

- [ADR-0005: Redpanda Data Orchestration](./0005-redpanda-data-orchestration.md) - Why Redpanda was chosen over alternatives
- [AWS Multi-Account Strategy](../aws-sso-dual-config.md) - Overall account structure

### When to Re-visit

- If regulatory requirements change to require dev/stage/prod in completely separate accounts
- If Redpanda introduces better namespace/tenant isolation features that reduce blast radius
- If operational overhead of managing multiple clusters becomes unsustainable
- If cross-account networking costs become prohibitive (currently minimal for S3 reads)

### Terraform Implementation

Code located at: `terraform/accounts/{preprod,prod}/shared-infrastructure/`
- `redpanda.tf`: Core cluster configuration
- `redpanda_vpc_config.tf`: Network infrastructure
- `redpanda_cdc_tgw_*.tf`: Transit Gateway routing to Chimera databases
