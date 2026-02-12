# Databricks Service Credential Module

This module creates a Unity Catalog Service Credential for accessing non-storage AWS services (Secrets Manager, Glue, Bedrock, Kinesis, etc.) from Databricks compute, including serverless.

## Features

- Creates a Unity Catalog service credential with `purpose = "SERVICE"`
- Supports IAM role-based authentication
- Manages grants with the `ACCESS` privilege
- Follows the same pattern as the storage-credential module

## Key Differences from Storage Credentials

| Feature | Storage Credential | Service Credential |
|---------|-------------------|-------------------|
| **Purpose** | Access to S3 storage | Access to non-storage AWS services |
| **Credential Vending** | **Downscoped to S3 paths** | **Full IAM role permissions** |
| **Valid Privileges** | READ_FILES, WRITE_FILES, CREATE_EXTERNAL_LOCATION | ACCESS |
| **Associated Resource** | External Location | None (direct service access) |

## Usage

```hcl
module "secrets_service_credential" {
  source = "../../../modules/databricks/service-credential"

  name         = "secrets-access"
  comment      = "Service credential for accessing AWS Secrets Manager"
  role_arn     = "arn:aws:iam::135624721198:role/databricks-service-credential-secrets"
  owner        = "data-eng-group"
  force_destroy = false

  grants = {
    "data-eng-group" = ["ACCESS"]
    "github-actions-sp" = ["ACCESS"]
  }
}
```

## Developer Usage

```python
import boto3

# Get a boto3 session with the service credential
session = boto3.Session(
    botocore_session=dbutils.credentials.getServiceCredentialsProvider('secrets-access'),
    region_name='us-east-1'
)

# Use the session to call AWS services
sm = session.client('secretsmanager')
secret = sm.get_secret_value(SecretId='databricks/my-secret')
print(secret['SecretString'])
```

## Requirements

- Databricks Runtime 16.2+ (Service Credentials GA)
- Unity Catalog enabled
- IAM role with appropriate trust policy and permissions

## IAM Role Setup

The IAM role must have:

1. **Trust policy** allowing Unity Catalog Master Role to assume it:
   ```json
   {
     "Effect": "Allow",
     "Principal": {
       "AWS": "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
     },
     "Action": "sts:AssumeRole",
     "Condition": {
       "StringEquals": {
         "sts:ExternalId": "<databricks-account-id>"
       }
     }
   }
   ```

2. **Self-assuming permission** (required by Unity Catalog since Jan 2025):
   ```json
   {
     "Effect": "Allow",
     "Principal": {
       "AWS": "arn:aws:iam::<account-id>:role/<role-name>"
     },
     "Action": "sts:AssumeRole"
   }
   ```

3. **Service permissions** for the target AWS service (e.g., Secrets Manager):
   ```json
   {
     "Effect": "Allow",
     "Action": [
       "secretsmanager:GetSecretValue",
       "secretsmanager:GetResourcePolicy"
     ],
     "Resource": "arn:aws:secretsmanager:*:*:secret:databricks/*"
   }
   ```

## Inputs

| Name | Description | Type | Required | Default |
|------|-------------|------|----------|---------|
| `name` | Name of the service credential | `string` | Yes | - |
| `role_arn` | ARN of the IAM role | `string` | Yes | - |
| `owner` | Owner of the service credential | `string` | Yes | - |
| `comment` | Description of the service credential | `string` | No | `""` |
| `force_destroy` | Allow deletion even if in use | `bool` | No | `false` |
| `grants` | Map of principal names to privileges | `map(list(string))` | No | `{}` |

## Outputs

| Name | Description |
|------|-------------|
| `name` | Name of the service credential |
| `id` | ID of the service credential |
| `credential_id` | Credential ID (alias for id) |

## Architecture

For detailed architecture documentation, diagrams, and usage patterns, see:
[`docs/databricks-service-credentials-architecture.md`](../../../../docs/databricks-service-credentials-architecture.md)

## Examples

### Secrets Manager Access

```hcl
module "secrets_access" {
  source = "../../../modules/databricks/service-credential"

  name     = "secrets-access"
  comment  = "Access AWS Secrets Manager"
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_service_credential_secrets_role_arn
  owner    = data.databricks_group.data_eng.display_name

  grants = {
    (data.databricks_group.data_eng.display_name) = ["ACCESS"]
    (data.databricks_service_principal.run_as_sp.application_id) = ["ACCESS"]
  }
}
```

### AWS Glue Catalog Access

```hcl
module "glue_access" {
  source = "../../../modules/databricks/service-credential"

  name     = "glue-catalog-access"
  comment  = "Access AWS Glue Data Catalog"
  role_arn = "arn:aws:iam::135624721198:role/databricks-service-credential-glue"
  owner    = data.databricks_group.data_eng.display_name

  grants = {
    (data.databricks_group.data_eng.display_name) = ["ACCESS"]
  }
}
```

## Best Practices

1. **Use descriptive names**: Names like `secrets-access`, `glue-access` clearly indicate the service
2. **Scope IAM permissions**: Use resource ARN patterns (e.g., `databricks/*`) to limit access
3. **Grant to groups**: Grant ACCESS to groups, not individual users
4. **Document naming conventions**: Use consistent prefixes for secrets/resources
5. **Test in dev first**: Always test in dev workspace before promoting to production

## Troubleshooting

### Access Denied Error

```
PermissionDenied: User does not have ACCESS privilege on service credential
```

**Solution**: Check grants with `SHOW GRANTS ON SERVICE CREDENTIAL \`<name>\``

### Could Not Assume Role

```
ClientError: An error occurred (AccessDenied) when calling the AssumeRole operation
```

**Solution**: 
- Verify ExternalId in IAM trust policy matches Databricks account ID
- Ensure role has self-assuming permission
- Check UC Master Role ARN is correct

## References

- [Databricks: Create Service Credentials](https://docs.databricks.com/aws/en/connect/unity-catalog/cloud-services/service-credentials)
- [Databricks: Use Service Credentials](https://docs.databricks.com/aws/en/connect/unity-catalog/cloud-services/use-service-credentials)
- [Terraform: databricks_credential resource](https://registry.terraform.io/providers/databricks/databricks/latest/docs/resources/credential)
- [Architecture Documentation](../../../../docs/databricks-service-credentials-architecture.md)
