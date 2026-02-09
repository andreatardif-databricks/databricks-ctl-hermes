---
id: 3
title: "Lakeflow Jobs vs Lakeflow Declarative Pipelines"
description: "Choose Lakeflow Declarative Pipelines (DLT) over classic Spark jobs for CDC bronze-to-silver processing in Databricks."
status: accepted
author: Akbar Pasha
tags:
  - databricks
  - data-pipelines
---

# Lakeflow Jobs vs Lakeflow Declarative Pipelines
AKA [Spark] Jobs vs Delta Live Tables (DLT)

# Context and Problem Statement
For our new data platform, we're going to use DABs to manage our Databricks jobs and resources (alongside Terraform when needed). For the first job, which is going to load the CDC events from bronze and write the consolidated data into the first silver table, we must decide if we implement it using classic Spark jobs running in Workflows (now called Lakeflow Jobs) or Databricks' DLT pipelines (now called Lakeflow Declarative Pipelines).

# Decision Drivers
1. Simplicity
2. Lowest effort to maintain
3. Scalability

# Considered Options
1. [Lakeflow Jobs](https://docs.databricks.com/aws/en/jobs/)
2. [Lakeflow Declarative Pipelines](https://docs.databricks.com/aws/en/ldp/)

# Decision Outcome
Chosen option: **Lakeflow Declarative Pipelines**, because it's simpler to manage and maintain for this use case (apply CDC changes) and scales well (according to Databricks). While for a job we would need to code all transformations and manage the Structured Streaming, DLT provides abstractions on top of it created to facilitate that process. Although DLT costs more, we're okay with this, considering we can move faster and focus on business outcome.
