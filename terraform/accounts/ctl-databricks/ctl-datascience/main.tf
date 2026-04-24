# terraform/accounts/ctl-databricks/research-impact-backup/main.tf
# Research & Impact team workspace backup infrastructure

# Extract role name from instance profile ARN
locals {
  instance_profile_role_name = element(split("/", var.databricks_instance_profile_arn), length(split("/", var.databricks_instance_profile_arn)) - 1)

  # Build a map of endpoint names to their group permissions
  # This allows us to preserve group permissions when adding service principals
  endpoint_group_permissions = {
    for config in var.serving_endpoint_group_permissions : config.group_name => {
      for endpoint in config.endpoints : endpoint => {
        group_name       = config.group_name
        permission_level = config.permission_level
      }
    }
  }

  # Flatten the map for easier lookup
  endpoint_groups_flat = merge([
    for group_name, endpoints in local.endpoint_group_permissions : {
      for endpoint, config in endpoints : endpoint => config
    }
  ]...)
}

# Prevent bucket recreation - update state mapping only
moved {
  from = module.backup_s3_bucket
  to   = module.research_impact_backup_s3_bucket
}

# S3 bucket for weekly backups of Research & Impact team workspace
module "research_impact_backup_s3_bucket" {
  source = "../../../modules/storage"

  bucket_name         = var.bucket_name
  enable_versioning   = true
  sse_algorithm       = "AES256"
  block_public_access = true

  # Lifecycle policy for automated data retention management
  lifecycle_rules = [
    {
      id      = "transition-to-glacier-and-expire"
      enabled = true
      expiration = {
        days = 365
      }
      transition = [
        {
          days          = 90
          storage_class = "GLACIER"
        }
      ]
      filter = {
        prefix = ""
      }
      noncurrent_version_expiration = null
    }
  ]

  # Bucket policy to enforce secure transport only
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          "arn:aws:s3:::${var.bucket_name}",
          "arn:aws:s3:::${var.bucket_name}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })

  common_tags = var.common_tags
  bucket_tags = {
    Name    = "Research and Impact Workspace Backup"
    Purpose = "databricks-workspace-backup"
    Team    = "research-impact"
  }
}

# IAM policy defining permissions for Research & Impact backup bucket access
module "research_impact_backup_access_policy" {
  source = "../../../modules/iam/policy"

  name        = "research-impact-backup-s3-access"
  description = "Grants access to Research & Impact workspace backup S3 bucket"
  path        = "/databricks/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3BucketAccess"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = module.research_impact_backup_s3_bucket.bucket_arn
      },
      {
        Sid    = "AllowS3ObjectAccess"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObjectAcl"
        ]
        Resource = "${module.research_impact_backup_s3_bucket.bucket_arn}/*"
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name    = "research-impact-backup-s3-access"
      Purpose = "databricks-backup-access"
    }
  )
}

# Attach backup access policy to Databricks instance profile role
module "attach_backup_policy_to_databricks_role" {
  source = "../../../modules/iam/role"

  create_role        = false
  existing_role_name = local.instance_profile_role_name
  policy_arns = {
    backup_s3_access = module.research_impact_backup_access_policy.arn
  }
}

# ==============================================================================
# SERVING ENDPOINT API ACCESS
# ==============================================================================
# Creates Databricks Service Principals with OBO tokens for accessing
# serving endpoints in the ctl-datascience workspace.
# Uses for_each for easy scaling - just add entries to serving_endpoint_access.

# ------------------------------------------------------------------------------
# AWS Secrets Manager Secrets for OBO Tokens
# ------------------------------------------------------------------------------
module "serving_endpoint_token_secrets" {
  source   = "../../../modules/aws-secret-manager"
  for_each = var.serving_endpoint_access

  secret_name           = "/databricks/${var.workspace_name}/${each.key}/token"
  secret_description    = "OBO token for ${each.key} to access Databricks serving endpoints"
  secret_value          = "{}" # Placeholder - actual token is written by service-principal module
  ignore_secret_changes = true # Token is managed by service-principal module
  purpose_tag           = "serving-endpoint-api-access"

  common_tags = merge(var.common_tags, {
    ServicePrincipal = each.key
    Workspace        = var.workspace_name
  })
}

# ------------------------------------------------------------------------------
# Service Principals for API Access
# ------------------------------------------------------------------------------
module "serving_endpoint_service_principals" {
  source   = "../../../modules/databricks/service-principal"
  for_each = var.serving_endpoint_access

  service_display_name = each.key
  workspace_name       = var.workspace_name
  region               = var.aws_region
  allow_cluster_create = false # Only needs endpoint access

  # OBO Token Configuration
  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = each.value.token_comment
  obo_token_lifetime_seconds = each.value.token_lifetime_seconds

  # Store token in AWS Secrets Manager
  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.serving_endpoint_token_secrets[each.key].secret_arn

  # Access Control - allow data-eng group to manage this service principal
  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [data.databricks_group.data_eng[0].acl_principal_id]
    }
  ]
}

# ------------------------------------------------------------------------------
# Serving Endpoint Permissions
# ------------------------------------------------------------------------------
module "serving_endpoint_permissions" {
  source   = "../../../modules/databricks/serving-endpoint"
  for_each = var.serving_endpoint_access

  endpoint_names       = each.value.endpoints
  service_principal_id = module.serving_endpoint_service_principals[each.key].application_id
  permission_level     = each.value.permission_level

  # Combine group permissions with extra SP grants from the OAuth M2M
  # migration. Layered into the same authoritative databricks_permissions
  # resource (rather than a parallel serving-endpoint module invocation) so
  # both SPs coexist during DATA-2085 without fighting over the endpoint ACL.
  additional_access_controls = concat(
    flatten([
      for endpoint in each.value.endpoints : [
        for group_config in var.serving_endpoint_group_permissions :
        {
          group_name           = group_config.group_name
          permission_level     = group_config.permission_level
          service_principal_id = null
          user_name            = null
        }
        if contains(group_config.endpoints, endpoint)
      ]
    ]),
    # DATA-2085: grant the parallel api-router OAuth M2M SP the same
    # permission on the same endpoints as the OBO SP. Removed together
    # with the OAuth SP block below once DATA-2088 decommissions OBO.
    each.key == "api-router" ? [
      {
        service_principal_id = module.api_router_service_principal_oauth.application_id
        group_name           = null
        user_name            = null
        permission_level     = each.value.permission_level
      }
    ] : []
  )
}

# ==============================================================================
# API ROUTER OAUTH M2M (DATA-2085)
# ==============================================================================
# Parallel to the for_each-generated api-router OBO SP above. Provides the
# preprod ConvoSim Lambda with OAuth M2M credentials to call
# message_monitoring_llm without a long-lived PAT.
#
# The credentials JSON (written into an AWS Secrets Manager secret in THIS
# ctl-databricks AWS account by the service-principal module) must be
# manually copied into the preprod AWS account secret
#   /databricks/ctl-datascience/serving-endpoint/message_monitoring_llm/service_principal_oauth_credentials
# by a team member with access to both accounts. Preprod intentionally does
# NOT configure a Databricks provider for ctl-datascience (see preprod
# convosim_lambda.tf for the security rationale).
#
# The CAN_QUERY grant on message_monitoring_llm is layered into the existing
# serving_endpoint_permissions["api-router"] invocation above via
# additional_access_controls.
#
# Decommissioned alongside the OBO SP in DATA-2088.
# ------------------------------------------------------------------------------

module "api_router_oauth_m2m_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/${var.workspace_name}/api-router/oauth_credentials"
  secret_description    = "OAuth M2M credentials for api-router SP (ConvoSim Lambda access to message_monitoring_llm)"
  secret_value          = "{}" # Placeholder - populated by service-principal module below
  ignore_secret_changes = true
  purpose_tag           = "serving-endpoint-api-access"

  common_tags = merge(var.common_tags, {
    ServicePrincipal = "api-router-oauth"
    Workspace        = var.workspace_name
  })
}

module "api_router_service_principal_oauth" {
  source = "../../../modules/databricks/service-principal"

  auth_method          = "oauth_m2m"
  workspace_host       = jsondecode(data.aws_secretsmanager_secret_version.databricks_config[0].secret_string).workspace_host
  service_display_name = "api-router-oauth"
  workspace_name       = var.workspace_name
  region               = var.aws_region
  allow_cluster_create = false

  add_to_pat_group = false
  create_obo_token = false

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.api_router_oauth_m2m_secret.secret_arn

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [data.databricks_group.data_eng[0].acl_principal_id]
    }
  ]
}
