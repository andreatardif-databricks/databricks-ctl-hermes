# VPC Peering Module

This Terraform module creates a VPC peering connection between two VPCs and automatically configures the necessary routes in both VPCs.

## Purpose

This module enables connectivity between Estuary's data plane VPC and other VPCs (such as the default VPC containing Aurora PostgreSQL) in the data-sandbox account.

## Features

- Creates VPC peering connection
- Automatically accepts peering (for same-account peering)
- Configures routes in both VPCs
- Supports multiple route tables per VPC

## Usage

```hcl
module "estuary_to_default_vpc_peering" {
  source = "../../modules/vpc-peering"

  vpc_id        = module.estuary_vpc.vpc_id
  vpc_cidr      = "10.0.0.0/16"
  peer_vpc_id   = data.aws_vpc.default.id
  peer_vpc_cidr = "172.31.0.0/16"

  peering_name = "estuary-to-default-vpc"
  auto_accept  = true

  requester_route_table_ids = data.aws_route_tables.estuary_vpc.ids
  accepter_route_table_ids  = ["rtb-02f471c77009214d2"]

  common_tags = {
    Environment = "data-sandbox"
    Purpose     = "estuary-aurora-connectivity"
  }
}
```

## Next Steps After Deployment

After the VPC peering is established, you need to update security groups to allow traffic:

```bash
# Add inbound rule to Aurora security group
aws ec2 authorize-security-group-ingress \
  --group-id sg-00bbb15def666c8b6 \
  --ip-permissions IpProtocol=tcp,FromPort=5432,ToPort=5432,IpRanges="[{CidrIp=10.0.0.0/16,Description='Allow PostgreSQL from Estuary VPC'}]" \
  --region us-east-1
```

## Inputs

| Name | Description | Type | Required |
|------|-------------|------|:--------:|
| vpc_id | ID of the requester VPC | string | yes |
| vpc_cidr | CIDR block of the requester VPC | string | yes |
| peer_vpc_id | ID of the accepter VPC | string | yes |
| peer_vpc_cidr | CIDR block of the accepter VPC | string | yes |
| peering_name | Name tag for the VPC peering connection | string | yes |
| auto_accept | Automatically accept the peering connection | bool | no (default: true) |
| requester_route_table_ids | List of route table IDs in the requester VPC | list(string) | yes |
| accepter_route_table_ids | List of route table IDs in the accepter VPC | list(string) | yes |
| common_tags | Common tags to apply to all resources | map(string) | no |

## Outputs

| Name | Description |
|------|-------------|
| vpc_peering_connection_id | ID of the VPC peering connection |
| vpc_peering_connection_status | Status of the VPC peering connection |
