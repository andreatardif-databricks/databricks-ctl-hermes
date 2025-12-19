# VPC Module

Terraform module for AWS VPC with optional VPC endpoints. Supports both **new VPC creation** and **existing VPC mode**.

## Usage

### New VPC (Default)

```hcl
module "vpc" {
  source = "../../modules/vpc"

  project_name = "myproject"
  environment  = "production"
  
  vpc_cidr             = "10.0.0.0/16"
  enable_nat_gateway   = true
  enable_vpc_endpoints = true
}
```

### Existing VPC Mode (Endpoints Only)

```hcl
module "vpc_endpoints" {
  source = "../../modules/vpc"

  project_name = "myproject"
  environment  = "production"

  use_existing_vpc            = true
  existing_vpc_id             = "vpc-12345678"
  existing_subnet_ids         = ["subnet-abc123", "subnet-def456"]
  existing_security_group_ids = ["sg-12345678"]

  enable_vpc_endpoints = true
  vpc_endpoints = {
    s3             = false
    secretsmanager = true  # Only create what you need
  }
}
```

## Key Variables

| Name | Description | Default |
|------|-------------|---------|
| use_existing_vpc | Enable existing VPC mode | false |
| existing_vpc_id | Existing VPC ID (required when use_existing_vpc=true) | null |
| existing_subnet_ids | Subnet IDs for Interface endpoints | [] |
| existing_security_group_ids | Security group IDs for endpoints | [] |
| enable_vpc_endpoints | Enable VPC endpoints | true |
| vpc_endpoints | Map of endpoints to enable | all true |

## Outputs

| Name | Description |
|------|-------------|
| vpc_id | VPC ID (existing or created) |
| vpc_endpoint_ids | Map of all VPC endpoint IDs |
