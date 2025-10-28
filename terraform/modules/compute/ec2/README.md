# EC2 Instance Module

A flexible, reusable Terraform module for creating AWS EC2 instances with configurable security groups, IAM roles, and user data templates.

## Features

- ✅ **Flexible Configuration**: Support for any EC2 use case (load testing, database access, bastion hosts, etc.)
- ✅ **Optional Components**: All features are optional and configurable
- ✅ **Security First**: IMDSv2 required, encrypted volumes, configurable security groups
- ✅ **Multiple User Data Options**: Template files, inline scripts, or base64 encoded
- ✅ **Custom IAM Policies**: Attach managed policies or define custom inline policies
- ✅ **Database Integration**: Optional security group rules for database access
- ✅ **SSM Support**: Optional AWS Systems Manager access for secure connections
- ✅ **Custom AMI Support**: Use default Amazon Linux 2023 or specify custom AMI

## Usage

### Basic Example (Bastion Host)

```hcl
module "bastion" {
  source = "../../modules/compute/ec2"

  project_name  = "myproject"
  environment   = "production"
  instance_name = "bastion"
  vpc_id        = "vpc-12345678"
  subnet_id     = "subnet-12345678"

  instance_type       = "t3.micro"
  key_name            = "my-keypair"
  associate_public_ip = true

  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["203.0.113.0/24"]
      description = "SSH from office"
    }
  ]

  common_tags = {
    ManagedBy = "Terraform"
  }
}
```

### JMeter Load Testing Instance

```hcl
module "jmeter" {
  source = "../../modules/compute/ec2"

  project_name  = "data"
  environment   = "sandbox"
  instance_name = "jmeter"
  vpc_id        = var.vpc_id
  subnet_id     = var.subnet_id

  instance_type        = "t3.medium"
  key_name             = var.key_name
  associate_public_ip  = true
  root_volume_size     = 30
  purpose              = "load-testing"

  user_data_template_path = "${path.module}/templates/jmeter_setup.sh.tpl"
  user_data_template_vars = {
    rds_endpoint = var.rds_endpoint
    rds_port     = 5432
    rds_database = "mydb"
  }

  database_config = {
    security_group_id = var.rds_security_group_id
    port              = 5432
  }

  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/8"]
      description = "SSH from VPC"
    }
  ]

  enable_ssm = true
}
```

### Chimera Database Testing Instance

```hcl
module "chimera_test" {
  source = "../../modules/compute/ec2"

  project_name  = "data"
  environment   = "sandbox"
  instance_name = "chimera-test"
  vpc_id        = var.vpc_id
  subnet_id     = var.private_subnet_id

  instance_type       = "t3.small"
  key_name            = var.key_name
  associate_public_ip = false
  purpose             = "database-testing"

  user_data_template_path = "${path.module}/templates/chimera_setup.sh"
  user_data_template_vars = {
    chimera_db_endpoint = var.chimera_db_endpoint
    cross_account_role  = var.cross_account_role_arn
  }

  custom_iam_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sts:AssumeRole"]
      Resource = var.cross_account_role_arn
    }]
  })

  enable_ssm = true
}
```

## Examples

Complete working examples are available in the `examples/` directory:

- **[bastion](./examples/bastion/)** - Simple bastion host with SSH and SSM access
- **[jmeter](./examples/jmeter/)** - JMeter load testing instance with database connectivity
- **[chimera](./examples/chimera/)** - Chimera database testing with cross-account access

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5.0 |
| aws | >= 5.0 |

## Providers

| Name | Version |
|------|---------|
| aws | >= 5.0 |

## Resources

| Name | Type |
|------|------|
| aws_ami.amazon_linux_2023 | data source |
| aws_ami.custom | data source |
| aws_instance.this | resource |
| aws_security_group.this | resource |
| aws_security_group_rule.ingress | resource |
| aws_security_group_rule.egress | resource |
| aws_security_group_rule.database_access | resource |
| aws_iam_role.this | resource |
| aws_iam_instance_profile.this | resource |
| aws_iam_role_policy_attachment.ssm | resource |
| aws_iam_role_policy_attachment.additional | resource |
| aws_iam_role_policy.custom | resource |

## Inputs

### Required Inputs

| Name | Description | Type |
|------|-------------|------|
| project_name | Name of the project | `string` |
| environment | Environment name (e.g., dev, staging, prod) | `string` |
| instance_name | Name identifier for the EC2 instance (used in resource naming) | `string` |
| vpc_id | VPC ID where EC2 instance will be created | `string` |
| subnet_id | Subnet ID where EC2 instance will be created | `string` |

### Optional Inputs

#### General Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| aws_region | AWS region | `string` | `null` |
| purpose | Purpose tag value for the instance | `string` | `"general-purpose"` |
| common_tags | Common tags to apply to all resources | `map(string)` | `{}` |
| additional_tags | Additional tags specific to this instance | `map(string)` | `{}` |

#### EC2 Instance Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| instance_type | EC2 instance type | `string` | `"t3.medium"` |
| ami_id | AMI ID to use (if null, uses latest Amazon Linux 2023) | `string` | `null` |
| ami_filter | Custom AMI filter | `object` | `null` |
| key_name | SSH key pair name | `string` | `null` |
| associate_public_ip | Associate public IP address | `bool` | `false` |
| enable_detailed_monitoring | Enable detailed CloudWatch monitoring | `bool` | `true` |
| ebs_optimized | Enable EBS optimization | `bool` | `null` |
| root_volume_size | Size of root volume in GB | `number` | `30` |
| root_volume_type | Type of root volume | `string` | `"gp3"` |
| root_volume_encrypted | Enable encryption for root volume | `bool` | `true` |
| root_volume_kms_key_id | KMS key ID for encryption | `string` | `null` |
| disable_api_termination | Enable EC2 Instance Termination Protection | `bool` | `false` |
| instance_metadata_options | Customize metadata options | `object` | See variables.tf |

#### User Data Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| user_data_template_path | Path to user data template file | `string` | `null` |
| user_data_template_vars | Variables to pass to template | `map(any)` | `{}` |
| user_data_base64 | Base64 encoded user data | `string` | `null` |
| user_data_replace_on_change | Replace instance when user data changes | `bool` | `false` |

#### Security Group Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| create_security_group | Whether to create a new security group | `bool` | `true` |
| security_group_ids | List of existing security group IDs | `list(string)` | `[]` |
| security_group_name | Name for the security group | `string` | `null` |
| security_group_description | Description for the security group | `string` | `"Security group for EC2 instance"` |
| security_group_ingress_rules | List of ingress rules | `list(object)` | `[]` |
| security_group_egress_rules | List of egress rules | `list(object)` | See variables.tf |

#### Database Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| database_config | Optional database connection config | `object` | `null` |

#### IAM Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| create_iam_instance_profile | Whether to create IAM instance profile | `bool` | `true` |
| iam_instance_profile_arn | ARN of existing IAM instance profile | `string` | `null` |
| iam_role_name | Name for the IAM role | `string` | `null` |
| iam_role_description | Description for the IAM role | `string` | `"IAM role for EC2 instance"` |
| enable_ssm | Enable AWS Systems Manager access | `bool` | `true` |
| additional_iam_policy_arns | List of additional policy ARNs | `list(string)` | `[]` |
| custom_iam_policy_json | Custom IAM policy in JSON | `string` | `null` |
| custom_iam_policy_name | Name for custom inline policy | `string` | `"custom-policy"` |

## Outputs

| Name | Description |
|------|-------------|
| instance_id | ID of the EC2 instance |
| instance_arn | ARN of the EC2 instance |
| instance_public_ip | Public IP address |
| instance_private_ip | Private IP address |
| instance_public_dns | Public DNS name |
| instance_private_dns | Private DNS name |
| instance_state | State of the instance |
| security_group_id | ID of the security group (if created) |
| security_group_ids | List of all security group IDs |
| iam_role_name | Name of the IAM role (if created) |
| iam_role_arn | ARN of the IAM role (if created) |
| iam_instance_profile_name | Name of the instance profile (if created) |
| iam_instance_profile_arn | ARN of the instance profile |
| availability_zone | AZ of the instance |
| subnet_id | Subnet ID |
| vpc_id | VPC ID |
| ami_id | AMI ID used |
| instance_type | Instance type |
| key_name | Key pair name |
| ssh_connection_command | SSH command (if applicable) |
| ssm_session_command | SSM command (if enabled) |
| instance | Full instance object |

## Migration Guide

### From Old JMeter-Specific Module

**Before:**
```hcl
module "jmeter_ec2" {
  source = "../../modules/compute/ec2"

  project_name = "data"
  environment  = "sandbox"
  aws_region   = "us-east-1"
  
  vpc_id    = var.vpc_id
  subnet_id = var.subnet_id
  key_name  = var.key_name
  
  rds_security_group_id = var.aurora_sg_id
  rds_endpoint          = var.aurora_endpoint
  rds_port              = 5432
  rds_database_name     = "mydb"
  rds_username          = "admin"
}
```

**After:**
```hcl
module "jmeter_ec2" {
  source = "../../modules/compute/ec2"

  project_name  = "data"
  environment   = "sandbox"
  instance_name = "jmeter"  # NEW: Required
  
  vpc_id    = var.vpc_id
  subnet_id = var.subnet_id
  key_name  = var.key_name
  
  # NEW: Optional user data with variables
  user_data_template_path = "${path.module}/templates/jmeter_setup.sh.tpl"
  user_data_template_vars = {
    rds_endpoint = var.aurora_endpoint
    rds_port     = 5432
    rds_database = "mydb"
    rds_username = "admin"
  }
  
  # NEW: Optional database config (replaces individual rds_* variables)
  database_config = {
    security_group_id = var.aurora_sg_id
    port              = 5432
  }
  
  # NEW: Explicit security group rules
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/8"]
      description = "SSH access"
    }
  ]
}
```

### Key Changes

1. **`instance_name` is now required** - Used for resource naming
2. **RDS variables consolidated** - Use `database_config` object instead of multiple `rds_*` variables
3. **User data is optional** - Provide `user_data_template_path` only if needed
4. **Security group rules explicit** - Define ingress rules via `security_group_ingress_rules`
5. **`aws_region` is optional** - Only needed for user data templates
6. **All outputs updated** - Resource names changed from `jmeter` to `this`

## Best Practices

1. **Security Groups**: Always restrict ingress rules to specific CIDR blocks or security groups
2. **SSH Keys**: Use AWS Systems Manager Session Manager instead of SSH when possible
3. **IAM Policies**: Follow principle of least privilege when defining custom policies
4. **User Data**: Keep user data scripts idempotent and testable
5. **Tags**: Always include `ManagedBy`, `Team`, and `Environment` tags
6. **Encryption**: Keep root volume encryption enabled (default)
7. **Monitoring**: Enable detailed monitoring for production instances

## Security Considerations

- **IMDSv2**: Instance metadata v2 is required by default
- **Encrypted Volumes**: Root volumes are encrypted by default
- **Security Groups**: No default ingress rules - must be explicitly defined
- **SSM**: Preferred over SSH for secure access
- **API Termination Protection**: Available via `disable_api_termination`

## Troubleshooting

### User Data Not Running

Check if user data template path is correct and variables are properly passed:
```bash
aws ec2 get-console-output --instance-id <instance-id>
```

### Security Group Issues

Verify security group rules are correctly defined:
```bash
aws ec2 describe-security-groups --group-ids <sg-id>
```

### IAM Permission Issues

Check the instance profile and attached policies:
```bash
aws iam list-attached-role-policies --role-name <role-name>
aws iam get-role-policy --role-name <role-name> --policy-name custom-policy
```

## Contributing

When adding new features:
1. Update variables in `variables.tf`
2. Add logic to `locals.tf` if needed
3. Update relevant resource files
4. Add example in `examples/`
5. Update this README

## License

This module is maintained by the Data Engineering team at Crisis Text Line.

## Authors

- Data Engineering Team

## Changelog

### Version 2.0.0 (2025-10-28)
- **Breaking Changes**: Complete refactor for flexibility
- Added support for custom AMIs
- Made all features optional and configurable
- Improved security with better defaults
- Added comprehensive examples
- Separated concerns into multiple files
