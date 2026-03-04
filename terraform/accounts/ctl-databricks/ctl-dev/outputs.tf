output "service_principal_id" {
  description = "The internal ID of the service principal"
  value       = module.github_actions_service_principal.service_principal_id
}

output "application_id" {
  description = "The application ID (UUID) of the service principal"
  value       = module.github_actions_service_principal.application_id
}

output "display_name" {
  description = "The display name of the service principal"
  value       = module.github_actions_service_principal.display_name
}

output "obo_token" {
  description = "The OBO token value (sensitive)"
  value       = module.github_actions_service_principal.obo_token
  sensitive   = true
}

output "obo_token_id" {
  description = "The ID of the OBO token"
  value       = module.github_actions_service_principal.obo_token_id
}

# ==============================================================================
# CATALOG OUTPUTS
# ==============================================================================

output "catalogs_created" {
  description = "Map of catalogs created"
  value       = module.catalog_creation_and_permissions.catalogs_created
}

output "catalog_grants_applied" {
  description = "List of catalogs that have grants applied"
  value       = module.catalog_creation_and_permissions.catalog_grants_applied
}

output "catalog_names" {
  description = "Map of catalog keys to full catalog names"
  value       = module.catalog_creation_and_permissions.catalog_names
}

# ==============================================================================
# CONVOSIM LAMBDA OUTPUTS
# ==============================================================================

output "convosim_lambda_function_name" {
  description = "Name of the ConvoSim Lambda function"
  value       = module.convosim_lambda.lambda_function_name
}

output "convosim_lambda_function_url" {
  description = "Public HTTPS endpoint for the ConvoSim Lambda"
  value       = module.convosim_lambda.lambda_function_url
}

output "convosim_lambda_arn" {
  description = "ARN of the ConvoSim Lambda function"
  value       = module.convosim_lambda.lambda_function_arn
}

# ==============================================================================
# SCHEMA OUTPUTS (Uncomment when schemas module is enabled)
# ==============================================================================

# output "schemas_created" {
#   description = "Map of schemas created"
#   value       = module.schemas.schemas_created
# }

# output "schema_grants_applied" {
#   description = "List of schemas that have grants applied"
#   value       = module.schemas.schema_grants_applied
# }

# output "schema_full_names" {
#   description = "Map of schema keys to full schema names"
#   value       = module.schemas.schema_full_names
# }

# ==============================================================================
# STORAGE CREDENTIAL AND EXTERNAL LOCATION OUTPUTS
# ==============================================================================

output "storage_credential_name" {
  description = "Name of the storage credential for redpanda cross-account access"
  value       = module.redpanda_storage_credential.name
}

output "storage_credential_id" {
  description = "ID of the storage credential for redpanda cross-account access"
  value       = module.redpanda_storage_credential.id
}

output "external_location_name" {
  description = "Name of the external location for redpanda bucket"
  value       = module.redpanda_external_location.name
}

output "external_location_url" {
  description = "URL of the external location"
  value       = module.redpanda_external_location.url
}

output "external_location_id" {
  description = "ID of the external location"
  value       = module.redpanda_external_location.id
}

# ==============================================================================
# LAKEFLOW CONNECT OUTPUTS
# ==============================================================================

output "chimera_dev_connection_id" {
  description = "Unique ID of the chimera-dev PostgreSQL connection"
  value       = module.chimera_dev_connection.connection_id
}

output "chimera_dev_connection_name" {
  description = "Name of the chimera-dev PostgreSQL connection"
  value       = module.chimera_dev_connection.name
}

output "chimera_dev_connection_url" {
  description = "URL of the chimera-dev PostgreSQL connection"
  value       = module.chimera_dev_connection.url
}

# ==============================================================================
# DATADOG SECRET SCOPE OUTPUTS
# ==============================================================================

output "datadog_secret_scope_name" {
  description = "Name of the Databricks secret scope for Datadog"
  value       = module.datadog_secret_scope.scope_name
}

output "datadog_secret_keys" {
  description = "List of secret keys in the Datadog secret scope"
  value       = module.datadog_secret_scope.secret_keys
}

# ==============================================================================
# RUN-AS SERVICE PRINCIPAL OUTPUTS
# ==============================================================================

output "run_as_sp_application_ids" {
  description = "Map of run-as SP name to application ID (UUID). Use these values in alchemy/environments/dev.yml for run_as_*_sp variables."
  value = {
    hermes     = data.databricks_service_principal.run_as_sp.application_id
    salesforce = module.run_as_service_principals["salesforce"].application_id
    alchemer   = module.run_as_service_principals["alchemer"].application_id
  }
}
