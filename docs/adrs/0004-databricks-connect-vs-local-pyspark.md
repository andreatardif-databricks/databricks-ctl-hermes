---
id: 4
title: "Databricks Connect vs Local PySpark"
description: "Use Databricks Connect for local development instead of a local PySpark installation for easier setup and DLT integration."
status: accepted
author: Akbar Pasha
tags:
  - databricks
  - developer-experience
---

# Databricks Connect vs local PySpark dev environment
Setup of local dev environment for data engineers

# Context and Problem Statement
For our new data platform, we're going to use DABs and DLT as stated [here](0003-lakeflow-jobs-vs-dlt-pipelines.md). Team also wants the ability to code locally so we can leverage other developer tools that integrate with VS Code. Thus we need to decide if we're going to use a remote Spark session running on Databricks or a Spark Session running locally (either installed using virtual environment or a Docker container) to run code during development and testing.

# Decision Drivers
1. Easier to setup
2. Lowest effort to maintain
3. Lowest costs

# Considered Options
1. [Databricks Connect](https://docs.databricks.com/aws/en/dev-tools/databricks-connect/python/)
2. Local installation (needs to be setup manually)

# Decision Outcome
Chosen option: **Databricks Connect**, because it's easier to setup and maintain compared to keep up to date packages (in either venv or Docker) and allows us to better integrate with DLT - we can test things on the same exact environment that they're going to run after deploy. Although this is going to cost more (a compute running during work hours), team has decided this is worth the investment for now as it is going to kick us off faster.

# Note
We'll also need to make sure we don't let anything attached to a compute outside working hours so we don't burn money on unused compute. We might need to setup a policy to control that, like shut down cluster automatically on certain conditions (TBD).
