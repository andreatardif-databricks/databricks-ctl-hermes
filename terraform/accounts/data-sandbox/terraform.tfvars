# terraform/accounts/data-sandbox/terraform.tfvars


# Project Configuration
project_name = "hermes"
environment  = "data-sandbox"

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS CONFIGURATION
# ==============================================================================
# chimera account ID from your chimera-dev environment
chimera_account_id     = "533267194638"
chimera_environment    = "dev"
chimera_database_name  = "chimera_backend"
chimera_database_user  = "chimera_data_eng_ro"
chimera_external_id    = "hermes-sandbox-chimera-access"
# Estuary Configuration
estuary_account_id = "770785070253" # Estuary's AWS account ID
estuary_external_id = "estuary-ctl-external-7860p"

# ==============================================================================
# JMETER EC2 CONFIGURATION
# ==============================================================================
jmeter_key_name = "hermes-jmeter-apasha"

# ==============================================================================
# EKS CONFIGURATION - Airbyte on Kubernetes
# ==============================================================================
# Using default VPC for EKS cluster
# To use custom VPC, update eks_vpc_id and eks_subnet_ids variables

# Uncomment to override defaults:
# eks_cluster_version = "1.30"
# eks_endpoint_public_access_cidrs = ["YOUR_IP/32"]  # Restrict access to your IP
