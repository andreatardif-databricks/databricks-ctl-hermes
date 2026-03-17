# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "prod"
aws_region   = "us-east-1"

# ==============================================================================
# DATABRICKS WORKSPACE CONFIGURATION
# ==============================================================================

databricks_workspace_ctl_prod = "ctl-prod"

# ==============================================================================
# DATABRICKS UNITY CATALOG
# ==============================================================================
# ctl-databricks account: 135624721198
# Role created in: ctl-databricks/shared-infrastructure
ctl_prod_uc_storage_credential_role_arn = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-prod"

# ==============================================================================
# COMMON TAGS
# ==============================================================================

common_tags = {
  Project     = "hermes"
  Environment = "prod"
  ManagedBy   = "terraform"
}
