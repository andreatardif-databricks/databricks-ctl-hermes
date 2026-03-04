# 0010: Use Project-Environment Prefix Naming for AWS Resource ARN Filtering

* Status: *accepted*
* Date Created: 2026-02-11
* Deciders: Eliseo Moreno, Emily Dresner, Akbar Pasha, Ankit Gupta
* Informed: Data Engineering, Platform Engineering

## Context

In shared AWS accounts (e.g., preprod, prod), multiple projects and services coexist under the same account. IAM roles — whether assumed by CI/CD pipelines, service principals, or human operators — need scoped permissions to manage only the resources they own without granting access to resources belonging to other projects or teams.

**Scope**: This ADR applies to **hermes self-managed resources only**. It does not propose changes to TRM common modules or cross-team naming conventions. Other teams may adopt similar patterns independently, but this decision governs only resources defined and deployed by the hermes project.

AWS IAM supports resource-level permissions through ARN patterns in policy statements. Wildcard-based ARN filtering (e.g., `arn:aws:lambda:{region}:{account}:function:{prefix}-*`) is the most practical way to scope permissions across resource types like Lambda functions, Secrets Manager secrets, SSM parameters, and S3 objects.

However, this approach only works if resource names follow a predictable, prefix-based convention aligned with the IAM policy wildcards. Without a naming standard, resources may fall outside the intended permission boundary — either failing to operate (too restrictive) or requiring overly broad wildcards like `*` that violate least privilege.

## Decision Drivers

- **Principle of least privilege**: IAM policies must scope permissions to the narrowest set of resources, avoiding broad `*` wildcards
- **Isolation in shared accounts**: Resources from different projects must be distinguishable by name prefix to enable per-project permission boundaries
- **Operability**: IAM principals must be able to access all resources within their project scope without per-resource ARN enumeration
- **Consistency**: A predictable convention reduces misconfiguration risk and makes IAM policies auditable
- **Scalability**: Adding new resources should not require IAM policy changes

## Considered Options

### 1. Standardized `{project}-{environment}` prefix

All resources use the pattern `{project}-{environment}-{service}`. IAM policies use `{project}-{environment}-*` wildcards.

### 2. Explicit ARN listing per resource

List every resource ARN individually in IAM policies. No naming convention required.

### 3. Tag-based access control (ABAC)

ABAC (Attribute-Based Access Control) is an authorization strategy that defines permissions based on tags (attributes) attached to users, roles, and AWS resources. Instead of creating individual policies for every user, ABAC allows administrators to create fewer, reusable policies that grant access based on matching tags (e.g., `Project=Alpha`), simplifying permission management at scale.

In practice, this means using AWS resource tags (e.g., `Project=hermes`, `Environment=preprod`) with `aws:ResourceTag` IAM conditions instead of ARN-based filtering.

**ABAC as a complementary mechanism**: Tags are already mandatory on hermes resources for cost allocation and billing tracking. ABAC could complement ARN prefix filtering where supported. However, as the **primary** IAM privilege-granting mechanism, ABAC has significant limitations: it does not work uniformly across AWS services. Several commonly used services have **no** ABAC support (API Gateway, CloudWatch, CloudFormation, Route 53, ACM, Cognito, Bedrock), and others have only **partial** support (Lambda — not layers; S3 — requires per-bucket opt-in; SQS, CloudWatch Logs, IAM, CloudFront). Even within services that support ABAC, not all actions honor `aws:ResourceTag` condition keys. ARN prefix filtering, by contrast, works universally because it operates on the resource name in the ARN — a fundamental IAM concept with no service-level opt-in required. See [AWS services that work with IAM](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_aws-services-that-work-with-iam.html) for the full ABAC support matrix.

For these reasons, this ADR selects ARN prefix filtering as the primary mechanism for IAM permission scoping, while recognizing that ABAC via tags remains valuable for cost tracking and can serve as an additional layer of access control where service support permits.

## Decision

We will use **standardized `{project}-{environment}` prefix naming** for all AWS resources in shared accounts.

**Naming pattern:** `{project}-{environment}-{service}`

| Segment         | Description                                                                                                  | Example            |
|-----------------|--------------------------------------------------------------------------------------------------------------|--------------------|
| `{project}`     | The repository or project name. Identifies which project owns the resource within a shared AWS account.      | `hermes`           |
| `{environment}` | The deployment environment. Maps to the AWS account or logical stage the resource is deployed to.            | `preprod`, `prod`  |
| `{service}`     | The service or component name in kebab-case. Identifies the specific function or purpose of the resource.    | `convosim-api-router` |

**IAM wildcard pattern:** `{project}-{environment}-*`

This ensures that:
1. IAM policies grant access only to resources within a project's namespace
2. New resources are automatically covered by existing policies as long as they follow the convention
3. Resources from different projects cannot be accidentally accessed or modified by another project's IAM principals
4. Permission boundaries are auditable by inspecting resource names alone

## Consequences

### Positive

- Enforces least privilege without per-resource IAM policy updates
- Clear ownership — any resource name immediately identifies its project and environment
- IAM policies are stable, auditable, and easy to reason about
- Convention is easy to validate in code review and CI checks
- Works uniformly across all IAM principals (CI/CD roles, service roles, human access)

### Negative

- Existing resources that don't follow the convention must be renamed, which may be destructive for some resource types (e.g., Lambda rename = destroy + recreate = new ARN)
- All hermes contributors must be aware of and follow the convention when creating new resources

### Risks

- Convention drift if not enforced within hermes
  - Mitigation: Encode the prefix in hermes Terraform module defaults (e.g., `project_name` and `environment` variables); add CI validation or PR review checklist for hermes infrastructure changes
- Renaming existing non-compliant resources may cause downtime
  - Mitigation: Plan renames as coordinated migrations with downstream consumers
