service_display_name = "hermes-production"
workspace_name       = "ctl-prod"
region               = "us-east-1"
add_to_pat_group     = true
create_obo_token     = true
obo_token_comment    = "GitHub Actions deployment token for ctl-prod"

# Catalog configuration - ctl-prod workspace details from plan document
workspace_id                      = "8325806705324807"
metastore_id                      = "898aaadd-cf61-4abd-94f5-d7174d6851d0"
external_contractors_workspace_id = "3962263658962859"

# Lakeflow Connect - chimera-dev database credentials (preprod account: 533267194638)
chimera_dev_secret_arn = "arn:aws:secretsmanager:us-east-1:533267194638:secret:chimera-dev/db-user/databricks_cdc_ro-RhmEtE"

# Datadog API key (ctl-databricks account: 135624721198)
datadog_api_key_secret_arn = "arn:aws:secretsmanager:us-east-1:135624721198:secret:datadog/databricks-integrations-api-key-4AYKu2"
