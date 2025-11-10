# IAM User Module

This module creates an IAM user with access keys automatically stored in AWS Secrets Manager. It eliminates the need to hardcode credentials in Terraform or manually manage access keys.

## Features

- ✅ **Automatic Access Key Generation**: AWS automatically generates access keys when the IAM user is created
- ✅ **Secure Credential Storage**: Access keys are immediately stored in AWS Secrets Manager
- ✅ **No Hardcoded Credentials**: Credentials never appear in Terraform configurations or logs
- ✅ **Flexible Policy Management**: Supports both inline policies and managed policy attachments
- ✅ **Configurable Secret Recovery**: Customizable recovery window for deleted secrets (0-30 days)
- ✅ **Proper Tagging**: All resources are tagged consistently for governance and cost tracking

## How It Works

### 1. IAM User Creation
The module creates an IAM user with the specified name and path:
```hcl
resource "aws_iam_user" "this" {
  name = var.name
  path = var.path
  tags = var.tags
}
```

### 2. Access Key Generation
Terraform creates an access key for the user. **AWS automatically generates**:
- Access Key ID (e.g., `AKIAIOSFODNN7EXAMPLE`)
- Secret Access Key (e.g., `wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY`)

```hcl
resource "aws_iam_access_key" "this" {
  user = aws_iam_user.this.name
}
```

### 3. Secrets Manager Storage
The module immediately stores both credentials in AWS Secrets Manager using the existing `aws-secret-manager` module:

- **Access Key ID Secret**: `{secret_path}/{user_name}/access-key-id`
- **Secret Access Key Secret**: `{secret_path}/{user_name}/secret-access-key`

This happens automatically during `terraform apply` - no manual intervention required.

## Usage

### Basic Example

```hcl
module "service_account" {
  source = "../../modules/iam/user"

  name = "my-service-account"
  path = "/service-accounts/"

  inline_policies = {
    s3-access = jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject"]
        Resource = "arn:aws:s3:::my-bucket/*"
      }]
    })
  }

  tags = {
    Environment = "production"
    Purpose     = "data-ingestion"
  }
}
```

### Advanced Example with Managed Policies

```hcl
module "redpanda_user" {
  source = "../../modules/iam/user"

  name = "redpanda-s3-ingest"
  path = "/service-accounts/"

  # Attach AWS managed policies
  policy_arns = [
    "arn:aws:iam::aws:policy/CloudWatchLogsReadOnlyAccess"
  ]

  # Add custom inline policies
  inline_policies = {
    s3-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Effect = "Allow"
          Action = [
            "s3:PutObject",
            "s3:GetObject",
            "s3:DeleteObject"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  # Custom secret path and recovery window
  secret_path                    = "redpanda"
  secret_recovery_window_in_days = 7

  tags = {
    Environment = "production"
    Purpose     = "redpanda-s3-access"
    Project     = "redpanda"
  }
}
```

## Retrieving Credentials

After the module is applied, retrieve credentials from AWS Secrets Manager:

### Using AWS CLI

```bash
# Get Access Key ID
aws secretsmanager get-secret-value \
  --secret-id redpanda/redpanda-s3-ingest/access-key-id \
  --query SecretString \
  --output text

# Get Secret Access Key
aws secretsmanager get-secret-value \
  --secret-id redpanda/redpanda-s3-ingest/secret-access-key \
  --query SecretString \
  --output text
```

### Using Terraform Outputs

```bash
# Get secret names from Terraform outputs
terraform output redpanda_s3_access_key_id_secret_name
terraform output redpanda_s3_secret_access_key_secret_name
```

### Programmatic Access (Python + Boto3)

```python
import boto3

secrets_client = boto3.client('secretsmanager', region_name='us-east-1')

# Retrieve Access Key ID
access_key_response = secrets_client.get_secret_value(
    SecretId='redpanda/redpanda-s3-ingest/access-key-id'
)
access_key_id = access_key_response['SecretString']

# Retrieve Secret Access Key
secret_key_response = secrets_client.get_secret_value(
    SecretId='redpanda/redpanda-s3-ingest/secret-access-key'
)
secret_access_key = secret_key_response['SecretString']

# Use credentials
s3_client = boto3.client(
    's3',
    aws_access_key_id=access_key_id,
    aws_secret_access_key=secret_access_key
)
```

## Secrets Manager Integration

This module leverages the existing `terraform/modules/aws-secret-manager` module to handle secret storage. The secrets are:

- **Encrypted at rest** using AWS KMS
- **Versioned** for audit and rollback purposes
- **Tagged** with consistent metadata
- **Protected** with configurable recovery windows

### Secret Naming Convention

Secrets follow this naming pattern:
```
{secret_path}/{user_name}/access-key-id
{secret_path}/{user_name}/secret-access-key
```

Example:
- `redpanda/redpanda-s3-ingest/access-key-id`
- `redpanda/redpanda-s3-ingest/secret-access-key`

### Recovery Window

When secrets are deleted (e.g., during `terraform destroy`), they enter a recovery window before permanent deletion:

- **Default**: 7 days
- **Configurable**: 0-30 days via `secret_recovery_window_in_days` variable
- **Immediate deletion**: Set to `0` for dev/test environments

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `name` | IAM user name | `string` | - | yes |
| `path` | Path to the user (e.g., `/service-accounts/`) | `string` | `"/"` | no |
| `policy_arns` | Set of managed IAM policy ARNs to attach | `set(string)` | `[]` | no |
| `inline_policies` | Map of inline policy names to JSON policy documents | `map(string)` | `{}` | no |
| `tags` | Tags to apply to IAM user and secrets | `map(string)` | `{}` | no |
| `secret_path` | Path prefix for secrets in Secrets Manager | `string` | `"iam-users"` | no |
| `secret_recovery_window_in_days` | Recovery window for deleted secrets (0-30 days) | `number` | `7` | no |

## Outputs

| Name | Description |
|------|-------------|
| `user_name` | IAM user name |
| `user_arn` | ARN of the IAM user |
| `user_unique_id` | Unique ID assigned by AWS |
| `access_key_id_secret_arn` | ARN of the secret containing the access key ID |
| `secret_access_key_secret_arn` | ARN of the secret containing the secret access key |
| `access_key_id_secret_name` | Name of the secret containing the access key ID |
| `secret_access_key_secret_name` | Name of the secret containing the secret access key |

## Security Considerations

### ✅ Best Practices Implemented

1. **No Credentials in Terraform State**: While access keys technically exist in state, they're immediately stored in Secrets Manager
2. **Least Privilege**: Users can be configured with minimal required permissions via inline policies
3. **Audit Trail**: All secret access is logged in CloudTrail
4. **Encryption**: Secrets are encrypted at rest using AWS KMS
5. **Recovery Window**: Prevents accidental permanent deletion

### ⚠️ Important Security Notes

- **Access Key Rotation**: This module does not implement automatic key rotation. Consider implementing a rotation strategy for production workloads.
- **Terraform State Security**: Ensure your Terraform state is stored securely (encrypted S3 backend with proper IAM controls)
- **Secret Access**: Limit IAM permissions to retrieve secrets (`secretsmanager:GetSecretValue`) to only necessary principals
- **Monitoring**: Enable CloudTrail logging and CloudWatch alarms for secret access patterns

### Credential Rotation Strategy

For production environments, consider implementing credential rotation:

1. **Manual Rotation**:
   ```bash
   # Create new access key (AWS limits: 2 keys per user)
   aws iam create-access-key --user-name redpanda-s3-ingest
   
   # Update secrets in Secrets Manager
   aws secretsmanager update-secret --secret-id redpanda/redpanda-s3-ingest/access-key-id --secret-string "NEW_KEY_ID"
   aws secretsmanager update-secret --secret-id redpanda/redpanda-s3-ingest/secret-access-key --secret-string "NEW_SECRET_KEY"
   
   # Test new credentials
   # ...
   
   # Delete old access key
   aws iam delete-access-key --user-name redpanda-s3-ingest --access-key-id "OLD_KEY_ID"
   ```

2. **Automated Rotation** (Future Enhancement):
   - Lambda function triggered on schedule
   - Rotates keys automatically
   - Updates Secrets Manager
   - Notifies on failure

## Comparison: IAM User vs IAM Role

### When to Use IAM User (This Module)

✅ **Use IAM User when:**
- Service doesn't support IAM role assumption (no STS support)
- Running outside AWS (on-premises, other clouds)
- Legacy application with hardcoded credential patterns
- Third-party service requires static access keys

### When to Use IAM Role

✅ **Use IAM Role when:**
- Running on AWS (EC2, ECS, Lambda, etc.)
- Kubernetes with IRSA (IAM Roles for Service Accounts)
- Modern application with AWS SDK support
- Cross-account access patterns
- **Recommended for most AWS workloads**

## Troubleshooting

### Access Denied Errors

If you receive `AccessDenied` errors when retrieving secrets:

1. **Check IAM Permissions**:
   ```bash
   aws sts get-caller-identity  # Verify your AWS identity
   ```

2. **Verify Secret Exists**:
   ```bash
   aws secretsmanager list-secrets --query 'SecretList[?Name==`redpanda/redpanda-s3-ingest/access-key-id`]'
   ```

3. **Check Secret Policy** (if custom policy is set):
   ```bash
   aws secretsmanager get-resource-policy --secret-id redpanda/redpanda-s3-ingest/access-key-id
   ```

### Secret Not Found

If secrets don't exist after applying Terraform:

1. **Check Terraform Output**:
   ```bash
   terraform output  # List all outputs
   ```

2. **Verify Module Execution**:
   ```bash
   terraform state list | grep secret  # Check secret resources in state
   ```

3. **Check AWS Console**: Navigate to Secrets Manager to verify secrets were created

### Access Key Limit Exceeded

AWS limits IAM users to 2 access keys maximum:

1. **List existing keys**:
   ```bash
   aws iam list-access-keys --user-name redpanda-s3-ingest
   ```

2. **Delete old key** (if needed):
   ```bash
   aws iam delete-access-key --user-name redpanda-s3-ingest --access-key-id AKIA...
   ```

## Examples

See the [data-sandbox configuration](../../../accounts/data-sandbox/main.tf) for a complete real-world example of this module in use.

## Related Modules

- [`terraform/modules/aws-secret-manager`](../../aws-secret-manager/): Secret storage backend used by this module
- [`terraform/modules/iam/role`](../role/): IAM role module for role-based authentication (recommended for AWS workloads)

## References

- [AWS IAM Users Documentation](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_users.html)
- [AWS Secrets Manager Documentation](https://docs.aws.amazon.com/secretsmanager/latest/userguide/intro.html)
- [IAM Best Practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [Managing Access Keys](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_credentials_access-keys.html)
