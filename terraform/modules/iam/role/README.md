# IAM Role Module

General-purpose IAM role module for creating AWS IAM roles with flexible assume role policies and managed policy attachments.

## Features

- **Flexible Assume Role Policies**: Support for both AWS principal ARNs and custom policy documents
- **Multiple Policy Attachments**: Attach multiple managed policies to the role
- **EC2 Instance Profile Support**: Optionally create an instance profile for EC2 use cases
- **Customizable Configuration**: Set IAM path, tags, and other role attributes
- **Merge Capabilities**: Merge custom assume role policies with principal ARNs

## Usage

### Basic Role with Assumable Principals

```hcl
module "iam_role" {
  source = "../../modules/iam/role"

  name = "my-service-role"
  path = "/service/"

  assumable_role_arns = [
    "arn:aws:iam::123456789012:role/admin-role",
    "arn:aws:iam::123456789012:role/developer-role"
  ]

  policy_arns = [
    "arn:aws:iam::aws:policy/ReadOnlyAccess"
  ]

  tags = {
    Environment = "production"
    Service     = "my-service"
    ManagedBy   = "terraform"
  }
}
```

### ECS Task Role

```hcl
data "aws_iam_policy_document" "ecs_assume_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

module "ecs_task_role" {
  source = "../../modules/iam/role"

  name = "ecs-task-role"
  assume_role_policy_json = data.aws_iam_policy_document.ecs_assume_role.json

  policy_arns = [
    "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
  ]

  tags = {
    Environment = "production"
    Service     = "my-ecs-service"
  }
}
```

### EC2 Instance Role with Instance Profile

```hcl
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

module "ec2_role" {
  source = "../../modules/iam/role"

  name             = "ec2-instance-role"
  instance_profile = true

  assume_role_policy_json = data.aws_iam_policy_document.ec2_assume_role.json

  policy_arns = [
    "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  ]

  tags = {
    Environment = "production"
    Purpose     = "compute-instance"
  }
}
```

### Lambda Execution Role

```hcl
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

module "lambda_role" {
  source = "../../modules/iam/role"

  name = "lambda-execution-role"
  assume_role_policy_json = data.aws_iam_policy_document.lambda_assume_role.json

  policy_arns = [
    "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole",
    "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
  ]

  tags = {
    Environment = "production"
    Service     = "my-lambda-function"
  }
}
```

### Cross-Account Access Role

```hcl
module "cross_account_role" {
  source = "../../modules/iam/role"

  name = "cross-account-access-role"

  assumable_role_arns = [
    "arn:aws:iam::111111111111:root",
    "arn:aws:iam::222222222222:root"
  ]

  policy_arns = [
    "arn:aws:iam::aws:policy/SecurityAudit"
  ]

  tags = {
    Environment = "production"
    Purpose     = "cross-account-audit"
  }
}
```

### S3 Bucket Access Role

```hcl
# Create a custom policy for bucket access
resource "aws_iam_policy" "bucket_access" {
  name = "s3-bucket-access-policy"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:PutObject"]
        Resource = "arn:aws:s3:::my-bucket/*"
      }
    ]
  })
}

# Use the module to create role with bucket access
module "bucket_role" {
  source = "../../modules/iam/role"

  name = "s3-bucket-access-role"
  
  assumable_role_arns = [
    "arn:aws:iam::123456789012:role/application-role"
  ]
  
  policy_arns = [
    aws_iam_policy.bucket_access.arn  # Attach custom bucket policy
  ]
}
```

### Role with Inline Policies

```hcl
# Using inline policies for role-specific permissions
module "service_role_with_inline" {
  source = "../../modules/iam/role"

  name = "service-role"
  
  assumable_role_arns = [
    "arn:aws:iam::123456789012:role/app-role"
  ]
  
  # Inline policies are embedded in the role and deleted with it
  inline_policies = {
    "s3-access" = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = ["s3:GetObject", "s3:PutObject"]
          Resource = "arn:aws:s3:::my-specific-bucket/*"
        }
      ]
    })
    
    "logs-access" = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "logs:CreateLogGroup",
            "logs:CreateLogStream",
            "logs:PutLogEvents"
          ]
          Resource = "arn:aws:logs:*:*:log-group:/my-service/*"
        }
      ]
    })
  }
}
```

### Role That Can Assume Other Roles

```hcl
# Create policy allowing this role to assume other roles
resource "aws_iam_policy" "assume_other_roles" {
  name = "assume-other-roles-policy"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Resource = [
          "arn:aws:iam::333333333333:role/target-role-1",  # Cross-account
          "arn:aws:iam::333333333333:role/target-role-2",
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/same-account-role"  # Same account
        ]
      }
    ]
  })
}

module "role_that_assumes_others" {
  source = "../../modules/iam/role"

  name = "role-with-assume-permissions"
  
  assumable_role_arns = [
    "arn:aws:iam::123456789012:role/my-app-role"
  ]
  
  policy_arns = [
    aws_iam_policy.assume_other_roles.arn  # Can assume other roles
  ]
}
```

### Multi-Purpose Role (Combined Capabilities)

```hcl
# Custom policies for multiple capabilities
resource "aws_iam_policy" "s3_access" {
  name = "s3-bucket-rw-policy"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:PutObject", "s3:ListBucket"]
        Resource = [
          "arn:aws:s3:::my-data-bucket",
          "arn:aws:s3:::my-data-bucket/*"
        ]
      }
    ]
  })
}

resource "aws_iam_policy" "cross_account_assume" {
  name = "cross-account-assume-policy"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Resource = [
          "arn:aws:iam::999999999999:role/analytics-role",
          "arn:aws:iam::888888888888:role/reporting-role"
        ]
      }
    ]
  })
}

# Create the flexible role with multiple capabilities
module "multi_purpose_role" {
  source = "../../modules/iam/role"

  name = "multi-purpose-role"
  path = "/application/"
  
  # Who can assume this role (trust policy)
  assumable_role_arns = [
    "arn:aws:iam::123456789012:role/app-role",
    "arn:aws:iam::456789012345:root"  # Cross-account
  ]
  
  # What this role can do (permissions)
  policy_arns = [
    aws_iam_policy.s3_access.arn,              # S3 bucket access
    aws_iam_policy.cross_account_assume.arn,   # Assume other roles
    "arn:aws:iam::aws:policy/CloudWatchLogsReadOnlyAccess"  # AWS managed policy
  ]
  
  tags = {
    Purpose = "Multi-purpose application role"
  }
}
```

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5.0 |
| aws | >= 5.0 |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| name | IAM role name | `string` | n/a | yes |
| path | The path to the role. For more information about paths, see IAM Identifiers in the IAM User Guide. Example: /cicd/ | `string` | `"/"` | no |
| assumable_role_arns | List of role ARNs that can assume this role | `list(string)` | `[]` | no |
| policy_arns | Set of IAM policy ARNs to attach to the role | `set(string)` | `[]` | no |
| inline_policies | Map of inline policy names to policy documents (JSON). Use for role-specific policies that shouldn't be reused across multiple roles. | `map(string)` | `{}` | no |
| tags | Tags to apply to the IAM role | `map(string)` | `{}` | no |
| assume_role_policy_json | Custom assume role policy JSON. If provided, this will be merged with assumable_role_arns. Use this for service principals or custom trust policies. | `string` | `null` | no |
| instance_profile | Whether to create an IAM instance profile for this role (required for EC2 instances) | `bool` | `false` | no |

## Outputs

| Name | Description |
|------|-------------|
| role | Name of the IAM role |
| role_arn | ARN of the IAM role |
| role_id | Unique ID of the IAM role |
| instance_profile_arn | ARN of the IAM instance profile (if created) |
| instance_profile_name | Name of the IAM instance profile (if created) |

## Notes

### Assume Role Policy Behavior

The module provides flexible assume role policy configuration:

1. **Using `assumable_role_arns` only**: Creates a basic assume role policy allowing the specified AWS principals to assume the role
2. **Using `assume_role_policy_json` only**: Uses the provided custom policy document
3. **Using both**: Merges the custom policy with the principal-based policy (useful for combining service principals with AWS principals)

### Instance Profile

Set `instance_profile = true` when creating a role that will be used by EC2 instances. This creates an IAM instance profile with the same name as the role, which is required for attaching the role to EC2 instances.

### Policy Attachments

The module supports two types of IAM policies:

#### Managed Policies (`policy_arns`)
- Created separately as `aws_iam_policy` resources
- Can be reused across multiple roles
- Versioned and managed independently
- Use for shared policies across resources
- Examples: AWS managed policies (e.g., `arn:aws:iam::aws:policy/ReadOnlyAccess`) or customer managed policies

#### Inline Policies (`inline_policies`)
- Embedded directly in the role
- Tightly coupled to the role lifecycle (deleted when role is deleted)
- Cannot be reused across roles
- Use for role-specific permissions that shouldn't be shared
- Good for simple, role-specific permissions

**Recommendation**: Use managed policies for reusable permissions and inline policies for role-specific, non-reusable permissions.

### Key Flexibility Points

The module is designed as a general-purpose building block that supports complex IAM scenarios:

- **`assumable_role_arns`** - Controls WHO can assume this role (trust policy). Supports both same-account and cross-account principals
- **`policy_arns`** - Controls WHAT this role can do (permissions). Can include managed policies for S3 access, role assumption, and any other AWS permissions
- **`inline_policies`** - Provides role-specific permissions that are tightly coupled to the role lifecycle
- **`assume_role_policy_json`** - Allows custom trust policies for service principals, OIDC, SAML, etc.

This flexibility enables use cases like:
- **Bucket Access Roles**: Attach custom S3 policies for read/write access to specific buckets (using either managed or inline policies)
- **Cross-Account Role Assumption**: Create roles that can be assumed by principals in other accounts, or roles that can assume roles in other accounts
- **Multi-Capability Roles**: Combine multiple permissions (S3 access, role assumption, managed policies) in a single role

## Related Modules

- `terraform/modules/iam/chimera` - Chimera-specific IAM resources
- `terraform/modules/iam/estuary` - Estuary-specific IAM resources
