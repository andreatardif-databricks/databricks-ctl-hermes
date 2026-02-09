---
id: 1
title: "Simple Terraform for Data Engineering"
description: "Evaluate IaC tooling options for managing data engineering infrastructure, selecting Spacelift with vanilla OpenTofu."
status: accepted
author: Akbar Pasha
tags:
  - infrastructure
  - terraform
---

# Title:  Simple Terraform for Data Engineering

* Status: *proposed*
* Date Created: 2025-08-26
* Deciders: Jon Langevin, John Giasi, Akbar Pasha, Emily Dresner, Louis Chen
* Informed: Ankit Gupta, Mike Chen

## Context and Problem Statement:

While the terraform scripts in the wakanda-data-pipelines repo aren't overtly unmanageable, they have systemic issues:

* They live off on their own in wakanda-data-pipelines instead of in a centralized owned and managed location to govern infrastructure with their own practices.  (https://github.com/wakanda-data-pipelines/provisioning)
* CTL doesn't have policies or controls over these terraform scripts causing drift and outages.
* The scripts don't practice terraform best practices.
* CTL is not organizationally aligned with how we want to manage our infrastructure as a more agile organization by having them run independently of the rest of the engineering organization.

## Decision Drivers:

We want to answer these questions with our solution --

1. What is the final state are we trying to reach with the Hermes MVP?
2. What tooling are we leveraging in production today?
3. What MVP options would comply closest with Royce's vision of [simplicity, consolidation and defragmentation](https://docs.google.com/document/d/1T3JkqBTIB7GA59-lDFAsfqBNti3hbuAvBVbekanMapc/edit?tab=t.0#heading=h.198j7g4hlomr)? 
4. What tooling solutions have the least learning curve?

Core inputs into the decision are: *simplicity*, *standardization*, and *decoupled team ownership*.

## Considered Options:

| Option                              | Simplicity                                                                | Standardization                                                                                                   | Decoupled Ownership                                                                              |
|--------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------|
| Spacelift and Vanilla OpenTofu       | OpenTofu is well known and 1.10 has features like native S3 state locking and global provider cache lock that makes it more manageable.         | CTL uses plenty of vanilla terraform today. Vanilla terraform easily conforms to terraform linters like terraform fmt. | Spacelift has attractive RBAC features in Spaces that may solve ownership issues between teams.        |
| Spacelift and Spacelift Blueprints   | Spacelift Blueprints goes out of its way to make creating infrastructure simple.                                                                | Spacelift Blueprints is unknown and it is unclear how portable they are should we need to migrate from Spacelift in the future. | Spacelift has attractive RBAC features in Spaces that may solve ownership issues between teams.        |
| Atmos                                | Simple text-based interface that is easy to script and drive. Terragrunt and Spacelift open source competitor that integrates OpenTofu and Helm together which allows for easy K8s with Terraform. However, none of us have used it in production so it is not yet validated. Adds fragmentation. We are not using K8s. | A little unclear how atmos solves decoupled ownership via the atlantis interface.                                 |                                                                                                       |
| Terragrunt                           | Straightforward language and .hcl files integrates with opentofu but requires learning an extra interface. Popular with CTL engineering staff.  | Open source solution that avoids vendor lock-in that uses a DAG to apply changes over a wide range of environments at once. Compatible with OpenTofu. Performance issues and complexity causes some concerns with the tooling. | No built-in decoupled ownership model.                                                                |

## Decision Outcome:

The team decided to leverage the spacelift with opentofu (plain vanilla) terraform plan as part of the Hermes (PostgresQL CDC Streaming) MVP.  Spacelift's implementation of isolated spaces for decoupling teams with strong RBAC and support for vanilla terraform checked enough boxes.
