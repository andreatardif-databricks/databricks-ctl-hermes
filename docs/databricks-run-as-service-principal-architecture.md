# Databricks Run-As Service Principal Architecture

## Purpose

Document the ownership model and Terraform patterns for Run-As Service Principals (SPs) used by Databricks Asset Bundles (DAB) and DLT pipelines.

This architecture is designed for:
- least privilege
- clear separation of responsibilities
- low-change bootstrap
- easy onboarding of future data-source pipelines

## Two-SP Pattern

We use a two-service-principal deployment model:

1. Deploy SP (github-actions)
   - used only by CI/CD (GitHub Actions)
   - authenticates with OBO token
   - deploys bundles and pipeline definitions

2. Run-As SP (pipeline identity)
   - used at runtime by DLT pipelines/jobs
   - no OBO token required
   - granted only the runtime permissions needed by data access + Unity Catalog

## Ownership Boundaries

### Bootstrap Layer (one-time setup)

Path examples:
- `terraform/bootstrap/ctl-databricks/ctl-dev/`
- `terraform/bootstrap/ctl-databricks/ctl-external-contractors/`

Responsibilities:
- Terraform state bucket/bootstrap infra
- GitHub Actions SP bootstrap wiring only

Non-responsibilities:
- do not manage evolving data-source run-as SPs here
- avoid recurring changes after workspace bootstrap is established

### Accounts Layer (ongoing workspace runtime)

Path examples:
- `terraform/accounts/ctl-databricks/ctl-dev/`
- `terraform/accounts/ctl-databricks/ctl-external-contractors/`

Responsibilities:
- create/manage run-as SPs for data-source pipelines
- grant github-actions SP `servicePrincipal.user` on those run-as SPs
- wire run-as SP permissions into Unity Catalog, storage credentials, external locations, service credentials, and volumes

## Scalable Terraform Pattern

In each workspace accounts `main.tf`, we define a single map and create run-as SPs via `for_each`.

```hcl
locals {
  run_as_service_principals_to_create = {
    salesforce = "us-east-1-salesforce"
    alchemer   = "us-east-1-alchemer"
  }

  run_as_service_principal_application_ids = merge(
    {
      hermes = data.databricks_service_principal.run_as_sp.application_id
    },
    {
      for key, module_ref in module.run_as_service_principals : key => module_ref.application_id
    }
  )
}

module "run_as_service_principals" {
  for_each = local.run_as_service_principals_to_create

  source = "../../../modules/databricks/service-principal"

  service_display_name = each.value
  workspace_name       = var.workspace_name
  region               = var.region
  add_to_pat_group     = false
  create_obo_token     = false
  allow_cluster_create = false
}
```

Then the deploy SP receives run-as binding rights from the same unified map:

```hcl
run_as_service_principal_ids = [
  for key in ["hermes", "salesforce", "alchemer"] : local.run_as_service_principal_application_ids[key]
]
```

## Why This Pattern

- keeps bootstrap stable after initial workspace provisioning
- removes duplicate module blocks as run-as SP count grows
- centralizes SP identity resolution in one map
- makes permission wiring deterministic and easier to audit
- reduces copy/paste drift across ctl-dev and ctl-external-contractors

## How to Add a New Run-As SP

Example: onboarding `hubspot`.

1. Add one entry to `run_as_service_principals_to_create` in both workspace accounts `main.tf` files:
   - `hubspot = "us-east-1-hubspot"`

2. Add `"hubspot"` to the explicit ordering list used by `run_as_service_principal_ids`.

3. Reference `local.run_as_service_principal_application_ids["hubspot"]` wherever runtime access is required:
   - Unity Catalog principals map
   - catalog/schema/volume grants
   - storage credential grants
   - external location grants
   - service credential grants

4. Apply workspace Terraform and validate DAB deploy can bind `run_as` successfully.

## Security Notes

- Run-as SPs should not receive OBO tokens.
- Deploy SP should only get `servicePrincipal.user` on approved run-as SPs.
- Keep permissions tightly scoped to required catalogs/schemas/credentials.
- Prefer adding permissions through shared local maps for auditability.

## Current Initial Data Sources

Run-as SPs currently onboarded with this pattern:
- salesforce
- alchemer

Hermes remains included in the unified run-as application-id map as an existing run-as identity.
