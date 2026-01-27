# Redpanda Terraform Modules

This directory contains reusable Terraform modules for managing Redpanda resources.

## Available Modules

### Infrastructure
- **[resource_group](./resource_group/)** - Logical container for organizing Redpanda resources
- **[network](./network/)** - Cloud networking configuration with BYOC/BYOVPC support
- **[cluster](./cluster/)** - Dedicated Redpanda cluster with PrivateLink support
- **[serverless_cluster](./serverless_cluster/)** - Serverless auto-scaling cluster

### Kafka Resources
- **[topic](./topic/)** - Kafka topic management
- **[user](./user/)** - SASL user authentication (SCRAM-SHA-256/512)
- **[acl](./acl/)** - Access control lists for Kafka resources

### Schema Registry
- **[schema](./schema/)** - Schema Registry schema management (AVRO/JSON/PROTOBUF)
- **[schema_registry_acl](./schema_registry_acl/)** - ACLs for Schema Registry resources

### RBAC (BYOC/Dedicated only)
- **[role](./role/)** - Role management for RBAC
- **[role_assignment](./role_assignment/)** - Assign roles to principals

### Data Pipelines
- **[pipeline](./pipeline/)** - Redpanda Connect data streaming pipelines

## Module Structure

Each module follows a consistent structure:
- `main.tf` - Resource definitions with terraform-docs header
- `variables.tf` - Input variables with validation
- `outputs.tf` - Output values

## Usage Pattern

### Basic Setup

```hcl
# Create resource group
module "rg" {
  source = "../../modules/orchestration/redpanda/resource_group"
  name   = "production"
}

# Create network
module "network" {
  source            = "../../modules/orchestration/redpanda/network"
  name              = "prod-network"
  resource_group_id = module.rg.id
  cloud_provider    = "aws"
  region            = "us-east-1"
  cluster_type      = "dedicated"
}

# Create cluster
module "cluster" {
  source            = "../../modules/orchestration/redpanda/cluster"
  name              = "prod-cluster"
  resource_group_id = module.rg.id
  network_id        = module.network.id
  cluster_type      = "dedicated"
  connection_type   = "public"
  throughput_tier   = "tier-1-aws-v2-x86"
  zones             = ["use1-az1", "use1-az2", "use1-az3"]
}

# Create topic
module "topic" {
  source            = "../../modules/orchestration/redpanda/topic"
  name              = "events"
  cluster_api_url   = module.cluster.cluster_api_url
  partition_count   = 6
  replication_factor = 3
}

# Create user
module "user" {
  source          = "../../modules/orchestration/redpanda/user"
  name            = "app-user"
  cluster_api_url = module.cluster.cluster_api_url
  password        = var.user_password
  mechanism       = "SCRAM-SHA-256"
}

# Grant ACL
module "acl" {
  source          = "../../modules/orchestration/redpanda/acl"
  cluster_api_url = module.cluster.cluster_api_url
  resource_type   = "TOPIC"
  resource_name   = module.topic.name
  resource_pattern_type = "LITERAL"
  principal       = "User:${module.user.name}"
  host            = "*"
  operation       = "ALL"
  permission_type = "ALLOW"
}
```

## Provider Configuration

These modules require the Redpanda Terraform provider:

```hcl
terraform {
  required_providers {
    redpanda = {
      source  = "redpanda-data/redpanda"
      version = "~> 1.5.0"
    }
  }
}

provider "redpanda" {
  client_id     = var.redpanda_client_id
  client_secret = var.redpanda_client_secret
}
```

## Important Notes

- **BYOC vs Dedicated vs Serverless**: 
  - BYOC (Bring Your Own Cloud) and Dedicated clusters support all features
  - Serverless clusters do NOT support: RBAC (roles), maintenance windows, or custom cluster configuration
  
- **PrivateLink Support**: Available for AWS (PrivateLink), Azure (Private Link), and GCP (Private Service Connect)

- **Deletion Protection**: Most resources have an `allow_deletion` parameter that must be set to `true` to allow deletion

- **Authentication**: Users are created with SASL SCRAM authentication. Passwords are marked sensitive.

- **RBAC**: Role-based access control is only available for BYOC and Dedicated clusters

## Documentation

Each module contains detailed usage examples in its `main.tf` file. Refer to individual module directories for specific configuration options.
