# terraform/accounts/data-sandbox/terraform.tfvars


# Project Configuration
project_name = "hermes"
environment  = "data-sandbox"

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS CONFIGURATION
# ==============================================================================
# chimera account ID from your chimera-dev environment
chimera_account_id    = "533267194638"
chimera_environment   = "dev"
chimera_database_name = "chimera_backend"
chimera_database_user = "chimera_data_eng_ro"
chimera_external_id   = "hermes-sandbox-chimera-access"

# Transit Gateway Route Table ID (managed by shared-infra account)
# NOTE: The route table association is managed by shared-infra account, not data-sandbox
# The attachment is already associated with tgw-rtb-07f15d0492a010114
# Setting to null prevents Terraform from trying to manage cross-account resource
transit_gateway_route_table_id = null

# Estuary Configuration
estuary_account_id  = "770785070253" # Estuary's AWS account ID
estuary_external_id = "estuary-ctl-external-7860p"

# ==============================================================================
# JMETER EC2 CONFIGURATION
# ==============================================================================
jmeter_key_name = "hermes-jmeter-apasha"
