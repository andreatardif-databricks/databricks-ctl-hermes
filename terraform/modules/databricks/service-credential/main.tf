/**
 * # Databricks Service Credential Module
 *
 * Creates a Unity Catalog service credential with IAM role configuration
 * and optional permission grants.
 *
 * ## Purpose
 * Service credentials define HOW to authenticate to non-storage AWS services
 * (Secrets Manager, Glue, Bedrock, Kinesis, etc.) from Databricks compute
 * including serverless.
 *
 * ## Key Differences from Storage Credentials
 * - `purpose = "SERVICE"` (not `"STORAGE"`)
 * - **No S3-path downscoping** — credentials include all permissions from the IAM role
 * - Access governed by `ACCESS` privilege (not `READ_FILES`/`WRITE_FILES`)
 * - No External Location concept — the credential gives direct access to the AWS service
 * - Uses the same trust pattern: UC Master Role → IAM Role with ExternalId
 *
 * ## Usage
 * ```hcl
 * module "secrets_service_credential" {
 *   source = "../../../modules/databricks/service-credential"
 *
 *   name         = "secrets-access"
 *   comment      = "Service credential for accessing AWS Secrets Manager"
 *   role_arn     = "arn:aws:iam::135624721198:role/databricks-service-credential-secrets"
 *   owner        = "data-eng-group"
 *   force_destroy = false
 *
 *   grants = {
 *     "data-eng-group" = ["ACCESS"]
 *     "github-actions-sp" = ["ACCESS"]
 *   }
 * }
 * ```
 *
 * ## Developer Usage
 * ```python
 * import boto3
 *
 * # Get a boto3 session with the service credential
 * session = boto3.Session(
 *     botocore_session=dbutils.credentials.getServiceCredentialsProvider('secrets-access'),
 *     region_name='us-east-1'
 * )
 *
 * # Use the session to call Secrets Manager
 * sm = session.client('secretsmanager')
 * secret = sm.get_secret_value(SecretId='databricks/my-secret-name')
 * print(secret['SecretString'])
 * ```
 */

# ==============================================================================
# SERVICE CREDENTIAL
# ==============================================================================

resource "databricks_credential" "this" {
  name          = var.name
  purpose       = "SERVICE"
  comment       = var.comment
  owner         = var.owner
  force_destroy = var.force_destroy

  aws_iam_role {
    role_arn = var.role_arn
  }
}

# ==============================================================================
# GRANTS
# ==============================================================================

locals {
  grant_entries = var.grants_list != null ? var.grants_list : [
    for principal, privileges in var.grants : {
      principal  = principal
      privileges = privileges
    }
  ]
}

moved {
  from = databricks_grants.this[0]
  to   = databricks_grants.this["default"]
}

resource "databricks_grants" "this" {
  for_each = length(local.grant_entries) > 0 ? { "default" = true } : {}

  credential = databricks_credential.this.id

  dynamic "grant" {
    for_each = local.grant_entries
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }
}
