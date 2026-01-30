---
id: 5
title: "Selection of RedPanda as Data Orchestration Tool"
description: "Select RedPanda as the unified orchestration and streaming backbone for fragmented data pipelines into Databricks."
status: accepted
author: Akbar Pasha
tags:
  - data-pipelines
  - streaming
  - infrastructure
---

# 0005: Selection of RedPanda as Data Orchestration Tool

* Status: *accepted*
* Date Created: 2025-12-17
* Deciders: Akbar Pasha, Emily Dresner, Ankit Gupta
* Informed: The rest of Build

## Context

The organization has a fragmented set of data pipelines responsible for ingesting, transforming, and delivering data to Databricks and other analytic platforms. Reliable orchestration and Change Data Capture (CDC) across heterogeneous sources (MySQL, PostgreSQL, HTTP APIs, logs, Jira, GitHub, Salesforce, etc.) is critical to business operations.

A market scan identified several commercial and open-source solutions, evaluated against a detailed rubric that included support for our sources, requirements for security, automated deployment, scalability, cost, SSO, and cloud compatibility. Candidates included Estuary, Airbyte, Mage.ai, Hevo, native AWS solutions, and RedPanda.

Key requirements included:
- Robust CDC/streaming ingestion from diverse sources.
- Automated provisioning and configuration: Terraform, CI/CD, or APIs.
- Scalability to high-throughput workloads.
- Encryption/security controls meeting enterprise standards.
- SSO and role-based access.
- Reasonable cost model for projected usage.

## Decision

We have selected **RedPanda** as our central orchestration and data streaming backbone. RedPanda will be used to orchestrate fragmented data pipelines and manage streaming ingestion into Databricks and related analytical destinations.

RedPanda was chosen due to:
- Good native support for MySQL, PostgreSQL, HTTP API endpoints, git, and JIRA, with Salesforce expected in 2026.
- Kafka-compatible streaming and strong operational characteristics (performance, scalability).
- Support for Kubernetes/Terraform automation, and a CLI (`rpk`) for flexible deployments.
- Clear pricing ($75K/year for tier 1 data, "all you can eat" for US/EU).
- Meets most security requirements, including SOC 2 certification and auditability, with some BYOC (Bring Your Own Cloud) deployment options.
- No major blockers or security review issues compared to other vendors.

## Consequences

**Benefits:**
- Unified orchestration and ingestion for most required data sources, enabling structured data flow into Databricks.
- Enterprise features around access control, security, encryption (at rest/in transit), and audit logging.
- Kubernetes and Terraform support fit existing DevOps/deployment practices.
- Reasonable, predictable cost.

**Trade-offs:**
- Limited Salesforce support until 2026; workaround required for that integration will involve Salesforce Lakeview Connect from Databricks.
- Connector support is not as broad as Airbyte or Estuary, but sufficient for initial scope.
- PostgreSQL connector still new and has not yet been hardened like other connectors.
- Requires operational maturity with Kafka-like systems.

**Alternatives Considered:**
- **Estuary**: 100% connector coverage, but failed security review (“break glass” scenarios, push model), so disqualified.
- **Airbyte**: 100% connector coverage, robust automation, security meets requirements; however, cost was excessive ($170K/yr).
- **Mage.ai**: Only supports Spark, no full CDC or SQL connectors; product maturity and business risk.
- **Hevo**: SaaS model; data leaves our boundary and not fully compatible with security requirements.
- **AWS Native/Glue**: Requires significant engineering (build vs buy), higher long-term TCO, and limited out-of-the-box orchestration features.


---

### Supporting Data

- [CDC Tools Rubric (docs/CDC-tools-rubric.md)](orchestration-engine/CDC-tools-rubric.md)
- [Detailed Tradeoff Matrix (docs/CDC-comparison-matrix.md)](orchestration-engine/CDC-comparison-matrix.md)
- [Vendor Deep Dive Q&A (docs/CDC-testing-questions.md)](orchestration-engine/CDC-testing-questions.md), [Part 2](orchestration-engine/CDC-testing-questions-part2.md)
- [Tradeoff Summary (Data Orchestration Tradeoffs)](https://miro.com/app/board/uXjVJ4LMiNE=/?share_link_id=486665620913)

This ADR serves as the formal architectural decision record for selecting RedPanda as the unified orchestration layer for fragmented data pipelines.
