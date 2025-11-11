# Transit Gateway Route Table Configuration

## Problem

The Transit Gateway (TGW) route table ID is managed by the **shared-infra account** and cannot be automatically discovered from the data-sandbox account due to cross-account access limitations.

## Solution

The route table ID must be manually configured via the `transit_gateway_route_table_id` variable.

## How to Find the Correct Route Table ID

### Option 1: Contact Shared-Infra Team
Ask the shared-infra team for the current TGW route table ID used for data-sandbox connectivity.

### Option 2: AWS Console (if you have access to shared-infra account)
1. Log in to AWS Console in the **shared-infra account**
2. Navigate to **VPC > Transit Gateways > Transit Gateway Route Tables**
3. Filter by Transit Gateway ID: `tgw-0249a7fee2d516c33`
4. Find the route table named "shared-infra" or similar
5. Copy the route table ID (format: `tgw-rtb-xxxxxxxxxxxxxxxxx`)

### Option 3: AWS CLI (if you have shared-infra account access)
```bash
AWS_PROFILE=shared-infra-admin aws ec2 describe-transit-gateway-route-tables \
  --filters "Name=transit-gateway-id,Values=tgw-0249a7fee2d516c33" \
  --query 'TransitGatewayRouteTables[*].[TransitGatewayRouteTableId,Tags[?Key==`Name`].Value|[0]]' \
  --output table
```

## How to Configure

### In terraform.tfvars
Uncomment and set the value in `terraform/accounts/data-sandbox/terraform.tfvars`:

```hcl
# Transit Gateway Route Table ID (managed by shared-infra account)
transit_gateway_route_table_id = "tgw-rtb-xxxxxxxxxxxxxxxxx"
```

### In Spacelift
Add the variable in Spacelift stack configuration:
- Variable name: `TF_VAR_transit_gateway_route_table_id`
- Value: `tgw-rtb-xxxxxxxxxxxxxxxxx`
- Mark as sensitive if needed

## What Happens Without the Route Table ID

If `transit_gateway_route_table_id` is `null` (default):
- ✅ TGW attachment will be created
- ❌ **No route table association** - traffic won't be routed
- ❌ **Chimera connectivity will NOT work**

## Error Messages

If the route table ID is incorrect or deleted:
```
Error: creating EC2 Transit Gateway Route Table Association: 
operation error EC2: AssociateTransitGatewayRouteTable, 
api error InvalidRouteTableID.NotFound: 
Transit Gateway Route Table tgw-rtb-xxxxxxxxxxxxxxxxx was deleted or does not exist.
```

**Solution**: Update the route table ID to the current value.

## Verification

After applying with a valid route table ID, verify the association:

```bash
AWS_PROFILE=data-sandbox-sso-administrator-access aws ec2 describe-transit-gateway-attachments \
  --transit-gateway-attachment-ids tgw-attach-07d1304399250f5a8 \
  --query 'TransitGatewayAttachments[0].Association'
```

Expected output should show:
```json
{
    "TransitGatewayRouteTableId": "tgw-rtb-xxxxxxxxxxxxxxxxx",
    "State": "associated"
}
```

## Related Resources

- Transit Gateway ID: `tgw-0249a7fee2d516c33` (owned by shared-infra)
- TGW Attachment ID: `tgw-attach-07d1304399250f5a8` (data-sandbox)
- Chimera Dev CIDR: `10.23.0.0/16`
