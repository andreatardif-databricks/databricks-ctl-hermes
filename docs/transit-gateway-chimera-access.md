# Transit Gateway Attachment for Chimera Cross-Account Access

## Overview

This document describes how to attach the `data-sandbox` VPC to the **existing** shared Transit Gateway (owned by the `shared-infra` account) to enable connectivity to Chimera resources in the `chimera-dev` account.

**Important**: We are **NOT creating a new Transit Gateway**. We are only:
1. Creating a VPC attachment to the existing Transit Gateway (`tgw-0249a7fee2d516c33`)
2. Adding routes in our VPC route tables to reach chimera-dev via the Transit Gateway

The Transit Gateway itself already exists in the `shared-infra` account and is shared organization-wide.

## Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│              Shared Transit Gateway (ALREADY EXISTS)                  │
│                    (tgw-0249a7fee2d516c33)                           │
│                                                                        │
│  Owner: shared-infra account (905418297396)                          │
│  Shared with: Entire organization (o-dm2drg3kkn)                     │
│  Auto Accept: Enabled                                                 │
└────────────┬──────────────────────────┬──────────────────────────────┘
             │                          │
             │ (EXISTING)               │ (NEW - We create this)
             │                          │
   ┌─────────▼──────────┐    ┌─────────▼──────────┐
   │   Chimera-Dev VPC  │    │  Data-Sandbox VPC  │
   │   10.23.0.0/16     │    │   10.0.0.0/16      │
   │                    │    │                    │
   │  - RDS Database    │    │  - EC2 Instances   │
   │  - App Resources   │    │  - Lambda          │
   └────────────────────┘    │  - Estuary VPC     │
                             └────────────────────┘
```

**What we're creating:**
- Transit Gateway VPC Attachment (attaching data-sandbox VPC to existing TGW)
- Routes in data-sandbox route tables pointing to chimera CIDRs

**What already exists:**
- Transit Gateway itself (in shared-infra account)
- Chimera-dev VPC attachment to the Transit Gateway

## Configuration Details

### Transit Gateway Information
- **Transit Gateway ID**: `tgw-0249a7fee2d516c33`
- **Owner Account**: shared-infra (905418297396)
- **Sharing**: Organization-wide (o-dm2drg3kkn)
- **Auto Accept Shared Attachments**: Enabled

### Network CIDRs
- **Chimera Dev VPC**: `10.23.0.0/16`
- **Chimera Staging VPC**: `10.24.0.0/16` (optional)
- **Data-Sandbox VPC**: `10.0.0.0/16`

## Terraform Module Structure

### Module: `terraform/modules/networking/transit_gateway`

**Note**: This module does NOT create a Transit Gateway. It only creates an attachment and routes.

This module handles:
1. **Creating a VPC attachment** to the existing shared Transit Gateway
2. **Adding routes** in data-sandbox route tables to reach chimera-dev (and optionally chimera-stg)
3. **Configuring DNS support** for cross-VPC name resolution

### Key Resources Created

1. **Transit Gateway VPC Attachment** (`aws_ec2_transit_gateway_vpc_attachment`)
   - Attaches the data-sandbox VPC to the **existing** shared Transit Gateway
   - References the Transit Gateway by ID (`tgw-0249a7fee2d516c33`)
   - Uses private subnets for the attachment
   - Enables DNS support for name resolution across VPCs
   - **Does NOT create the Transit Gateway itself**

2. **Routes** (`aws_route`)
   - Adds routes to chimera-dev CIDR (10.23.0.0/16) in all private route tables
   - Routes point to the existing Transit Gateway
   - Optionally adds routes to chimera-stg CIDR (10.24.0.0/16)

## Usage

### Enable Transit Gateway Access

In your Terraform configuration:

```hcl
module "chimera_transit_gateway" {
  source = "../../modules/networking/transit_gateway"

  project_name = "hermes"
  environment  = "data-sandbox"

  # Transit Gateway Configuration
  transit_gateway_id = "tgw-0249a7fee2d516c33"

  # VPC Configuration
  vpc_id     = module.estuary_vpc.vpc_id
  subnet_ids = module.estuary_vpc.private_subnet_ids

  # Route Tables
  route_table_ids = module.estuary_vpc.private_route_table_ids

  # Chimera Networks
  chimera_dev_cidr         = "10.23.0.0/16"
  chimera_stg_cidr         = "10.24.0.0/16"
  enable_chimera_stg_route = false  # Set to true if staging access needed
}
```

### Configuration Variables

Variables in [`terraform/accounts/data-sandbox/variables.tf`](../terraform/accounts/data-sandbox/variables.tf):

```hcl
variable "transit_gateway_id" {
  default = "tgw-0249a7fee2d516c33"
}

variable "enable_transit_gateway" {
  default = true
}

variable "chimera_dev_cidr" {
  default = "10.23.0.0/16"
}

variable "enable_chimera_stg_route" {
  default = false  # Enable only if staging access needed
}
```

## Deployment Steps

### 1. Apply Terraform Configuration

This will create:
- A VPC attachment to the existing Transit Gateway
- Routes in your private route tables

**It will NOT create the Transit Gateway itself** (that already exists in shared-infra).

```bash
cd terraform/accounts/data-sandbox
terraform init
terraform plan  # Review that we're only creating attachment and routes
terraform apply
```

### 2. Verify Transit Gateway Attachment

After applying, the Transit Gateway will **automatically accept** the attachment (since auto-accept is enabled).

Check the attachment status:

```bash
aws ec2 describe-transit-gateway-vpc-attachments \
  --transit-gateway-attachment-ids <attachment-id> \
  --region us-east-1
```

Expected state: `available` (should transition from `pending` to `available` within a few seconds)

### 3. Verify Routes

Check that routes to chimera-dev are created:

```bash
aws ec2 describe-route-tables \
  --filters "Name=vpc-id,Values=<your-vpc-id>" \
  --query 'RouteTables[*].Routes[?DestinationCidrBlock==`10.23.0.0/16`]' \
  --region us-east-1
```

## Security Considerations

### Required Security Group Rules

**On Chimera Side** (chimera-dev account):
- The RDS security group must allow inbound traffic from data-sandbox VPC CIDR (`10.0.0.0/16`)
- Port: 5432 (PostgreSQL)

Example rule:
```hcl
ingress {
  description = "PostgreSQL from data-sandbox"
  from_port   = 5432
  to_port     = 5432
  protocol    = "tcp"
  cidr_blocks = ["10.0.0.0/16"]
}
```

**On Data-Sandbox Side**:
- Ensure outbound rules allow traffic to chimera-dev CIDR (`10.23.0.0/16`)
- Port: 5432 (PostgreSQL)

## Testing Connectivity

### 1. Test Network Connectivity

From an EC2 instance or Lambda in the data-sandbox VPC:

```bash
# Test basic connectivity
telnet <chimera-db-endpoint> 5432

# Or use nc
nc -zv <chimera-db-endpoint> 5432
```

### 2. Test Database Connection

Using `psql`:

```bash
psql -h shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com \
     -p 5432 \
     -U chimera_data_eng_ro \
     -d chimera
```

### 3. Check Route Propagation

Verify routes are properly configured:

```bash
# From an instance in the data-sandbox VPC
ip route show | grep 10.23.0.0
```

## Troubleshooting

### Issue: Cannot connect to Chimera database

**Possible Causes:**
1. Transit Gateway attachment not in "available" state
2. Security groups not configured correctly
3. Routes not properly added to route tables
4. DNS resolution issues

**Solutions:**
1. Check attachment state:
   ```bash
   aws ec2 describe-transit-gateway-vpc-attachments \
     --filters "Name=transit-gateway-id,Values=tgw-0249a7fee2d516c33" \
     --region us-east-1
   ```

2. Verify security group rules on both sides

3. Check route table entries:
   ```bash
   terraform output transit_gateway_info
   ```

4. Test DNS resolution:
   ```bash
   nslookup <chimera-db-endpoint>
   ```

### Issue: Routes not appearing in route tables

**Possible Causes:**
1. Transit Gateway attachment creation failed
2. Route table IDs not properly passed to module
3. Dependency issues between resources

**Solutions:**
1. Check Terraform state:
   ```bash
   terraform state list | grep transit_gateway
   ```

2. Verify route table IDs are correct:
   ```bash
   terraform output -json | jq '.estuary_setup_info.value'
   ```

3. Manually verify in AWS Console: VPC → Route Tables → Routes

## Cost Considerations

Transit Gateway pricing includes:
- **Attachment fee**: $0.05 per hour per attachment
- **Data transfer**: $0.02 per GB processed

Estimated monthly cost for one attachment:
- Attachment: ~$36/month
- Data transfer: Varies based on usage

## References

- [AWS Transit Gateway Documentation](https://docs.aws.amazon.com/vpc/latest/tgw/)
- [Transit Gateway Resource Sharing](https://docs.aws.amazon.com/ram/latest/userguide/working-with-sharing.html)
- [Chimera Cross-Account Access Documentation](./chimera-terraform-infrastructure.md)

## Next Steps

After Transit Gateway is configured:

1. Update security groups on chimera side to allow data-sandbox traffic
2. Test database connectivity from Lambda/EC2
3. Update application connection strings to use chimera database endpoint
4. Monitor Transit Gateway metrics in CloudWatch
5. Set up alerts for attachment state changes

## Outputs

After successful deployment, check these outputs:

```bash
terraform output transit_gateway_attachment_id
terraform output transit_gateway_info
terraform output chimera_connectivity_guide
```

## Rollback Instructions

To remove Transit Gateway configuration:

```bash
# Set enable_transit_gateway to false
terraform apply -var="enable_transit_gateway=false"

# Or destroy specific resources
terraform destroy -target=module.chimera_transit_gateway
```

**Note**: Removing the attachment will immediately break connectivity to Chimera resources.
