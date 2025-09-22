# terraform/accounts/data-sandbox/terraform.tfvars


# Project Configuration
project_name = "hermes"
environment  = "data-sandbox"

# Estuary Configuration
estuary_account_id = "770785070253" # Estuary's AWS account ID
estuary_external_id = "estuary-ctl-external-7860p"

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS CONFIGURATION
# ==============================================================================
# TODO: Replace with actual chimera account ID from your chimera-dev environment
chimera_account_id     = "533267194638"
chimera_environment    = "dev"
chimera_database_name  = "chimera"
chimera_database_user  = "chimera_data_eng_ro"
chimera_external_id    = "hermes-sandbox-chimera-access"