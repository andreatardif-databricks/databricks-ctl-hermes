service_display_name = "hermes-development"
workspace_name       = "ctl-dev"
region               = "us-east-1"
add_to_pat_group     = true
create_obo_token     = true
obo_token_comment    = "GitHub Actions deployment token for ctl-dev"

# Catalog configuration - from Wakanda workspace-vars.yaml
workspace_id = "1009395516204818"
metastore_id = "898aaadd-cf61-4abd-94f5-d7174d6851d0"

# Lakeflow Connect - chimera-dev database credentials (preprod account: 533267194638)
chimera_dev_secret_arn = "arn:aws:secretsmanager:us-east-1:533267194638:secret:chimera-dev/db-user/databricks_cdc_ro-RhmEtE"

# Datadog API key for pipeline event logging (data-sandbox account: 851725615284)
datadog_api_key_secret_arn = "arn:aws:secretsmanager:us-east-1:851725615284:secret:datadog/aws-sandbox-api-key-ISOWIQ"
