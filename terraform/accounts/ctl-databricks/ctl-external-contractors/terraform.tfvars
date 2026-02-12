service_display_name = "hermes-development"
workspace_name       = "ctl-external-contractors"
region               = "us-east-1"
add_to_pat_group     = true
create_obo_token     = true
obo_token_comment    = "GitHub Actions deployment token for ctl-external-contractors"

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-external-contractors"
  ManagedBy   = "terraform"
}

# Catalog configuration - from Wakanda workspace-vars.yaml
workspace_id = "3962263658962859"
metastore_id = "898aaadd-cf61-4abd-94f5-d7174d6851d0"

# Datadog API key (ctl-databricks account: 135624721198)
datadog_api_key_secret_arn = "arn:aws:secretsmanager:us-east-1:135624721198:secret:datadog/databricks-integrations-api-key-4AYKu2"
