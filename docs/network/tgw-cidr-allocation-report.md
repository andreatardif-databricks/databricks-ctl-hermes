# Transit Gateway CIDR Allocation Report

**Generated:** 2025-12-08
**Region:** us-east-1
**Primary TGW:** `tgw-0249a7fee2d516c33` (shared-infra Transit Gateway)

## Executive Summary

This report documents all CIDR ranges currently routed through the shared-infra Transit Gateway to help identify non-conflicting CIDR blocks for new VPC deployments (e.g., Redpanda in data-sandbox).

### Key Finding: CIDR Conflict Identified
- **Redpanda VPC** in data-sandbox uses `10.1.0.0/16`
- **us-staging VPC** also uses `10.1.0.0/16` and is already attached to TGW
- This prevents Redpanda from connecting to other VPCs via TGW

---

## Transit Gateways in shared-infra

| TGW ID | Description | Region | Status |
|--------|-------------|--------|--------|
| `tgw-0249a7fee2d516c33` | shared-infra Transit Gateway (PRIMARY) | us-east-1 | available |
| `tgw-04aa2951c1c489a85` | Central Transit Gateway for Shared Infra | us-east-1 | available |
| `tgw-0700a0bb7bb89ed18` | central-shared-infra-client-vpn-tgw | us-east-1 | available |
| `tgw-011610855b988030e` | shared-infra-eu-west-2 | eu-west-2 | available |

---

## Account Reference

| Account ID | Account Name | Purpose |
|------------|--------------|---------|
| 905418297396 | shared-infra | Transit Gateway owner, Client VPN |
| 851725615284 | data-sandbox | Data engineering sandbox, Redpanda |
| 533267194638 | preprod | Pre-production (chimera-dev) |
| 471112657116 | prod | Production |
| 703136292488 | us-primary | US Primary workloads |
| 695300896626 | us-orchestration | US Orchestration |
| 092841053073 | us-staging | US Staging (legacy) |

---

## Primary TGW Route Table (tgw-rtb-07f15d0492a010114)

### Direct VPC Attachments

| CIDR | Account | VPC ID | Attachment ID | Type | Notes |
|------|---------|--------|---------------|------|-------|
| `10.0.0.0/16` | data-sandbox (851725615284) | vpc-09df9f70e5f2f50f0 | tgw-attach-07d1304399250f5a8 | static | hermes-data-sandbox-vpc |
| `10.1.0.0/16` | us-staging (092841053073) | vpc-331d0955 | tgw-attach-08d16d3b91e6caa4b | propagated | **CONFLICT with Redpanda** |
| `10.23.0.0/16` | preprod (533267194638) | vpc-0c54bfe0171591ec3 | tgw-attach-0060b139401158282 | static | chimera-dev-us-east-1 |
| `10.254.0.0/17` | shared-infra (905418297396) | vpc-08db0fd5e9ec5e82c | tgw-attach-0fc5ab5f5b3f1483f | propagated | shared-infra VPC |
| `10.254.128.0/17` | shared-infra (905418297396) | vpc-08db0fd5e9ec5e82c | tgw-attach-0fc5ab5f5b3f1483f | static | shared-infra VPC |
| `172.31.0.0/16` | shared-infra (905418297396) | vpc-09e018f421f8fb38c | tgw-attach-0092cc93158ea2a20 | propagated | Default VPC |

### TGW Peering Routes (to other TGWs)

| CIDR | Peered TGW | Attachment ID | Type | Likely Destination |
|------|------------|---------------|------|-------------------|
| `10.3.0.0/16` | tgw-06fb2334755e7ab54 | tgw-attach-025e51188a8d81375 | static | UK region |
| `10.4.0.0/16` | tgw-06fb2334755e7ab54 | tgw-attach-025e51188a8d81375 | static | UK region |
| `10.5.0.0/16` | tgw-06fb2334755e7ab54 | tgw-attach-025e51188a8d81375 | static | UK region |
| `10.6.0.0/23` | tgw-06fb2334755e7ab54 | tgw-attach-025e51188a8d81375 | static | UK region |
| `10.7.0.0/16` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |
| `10.8.0.0/16` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |
| `10.9.0.0/16` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |
| `10.10.0.0/23` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |
| `10.11.0.0/16` | tgw-05d8415935948b873 | tgw-attach-047376f0b7013ee08 | static | Other region |
| `10.12.0.0/16` | tgw-05d8415935948b873 | tgw-attach-047376f0b7013ee08 | static | Other region |
| `10.13.0.0/16` | tgw-05d8415935948b873 | tgw-attach-047376f0b7013ee08 | static | Other region |
| `10.14.0.0/23` | tgw-05d8415935948b873 | tgw-attach-047376f0b7013ee08 | static | Other region |
| `10.26.0.0/16` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |
| `10.27.0.0/16` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |
| `10.28.0.0/16` | tgw-04e8dc2200b70d8c5 | tgw-attach-0cbbfc16ab21bccb2 | static | IE region |

### Blackhole Routes

| CIDR | Notes |
|------|-------|
| `0.0.0.0/0` | Default route blackholed (no internet egress via TGW) |

---

## CIDR Allocation Summary

### Currently Allocated /16 Ranges in 10.0.0.0/8

```
10.0.0.0/16   - data-sandbox (hermes VPC)
10.1.0.0/16   - us-staging (legacy) - CONFLICTS WITH REDPANDA
10.3.0.0/16   - UK region (via peering)
10.4.0.0/16   - UK region (via peering)
10.5.0.0/16   - UK region (via peering)
10.7.0.0/16   - IE region (via peering)
10.8.0.0/16   - IE region (via peering)
10.9.0.0/16   - IE region (via peering)
10.11.0.0/16  - Other region (via peering)
10.12.0.0/16  - Other region (via peering)
10.13.0.0/16  - Other region (via peering)
10.23.0.0/16  - preprod (chimera-dev)
10.26.0.0/16  - IE region (via peering)
10.27.0.0/16  - IE region (via peering)
10.28.0.0/16  - IE region (via peering)
10.254.0.0/16 - shared-infra (split into /17s)
172.31.0.0/16 - shared-infra (default VPC)
```

### Smaller Allocations

```
10.6.0.0/23   - UK region
10.10.0.0/23  - IE region
10.14.0.0/23  - Other region
```

---

## Available CIDR Ranges for New Allocations

### Recommended for Redpanda (data-sandbox)

| CIDR | Size | Status | Recommendation |
|------|------|--------|----------------|
| `10.50.0.0/16` | 65,536 IPs | **AVAILABLE** | **Recommended for Redpanda** |
| `10.51.0.0/16` | 65,536 IPs | AVAILABLE | Future data-sandbox expansion |
| `10.52.0.0/16` | 65,536 IPs | AVAILABLE | Future data-sandbox expansion |

### Other Available /16 Ranges

| CIDR Range | Notes |
|------------|-------|
| `10.2.0.0/16` | Available - between existing allocations |
| `10.15.0.0/16` - `10.22.0.0/16` | Available - large contiguous block |
| `10.24.0.0/16` - `10.25.0.0/16` | Available |
| `10.29.0.0/16` - `10.49.0.0/16` | Available - large contiguous block |
| `10.53.0.0/16` - `10.253.0.0/16` | Available - very large contiguous block |

---

## CIDR Allocation Strategy

### Recommended Allocation Scheme

To avoid future conflicts and maintain organization:

| Range | Purpose | Owner |
|-------|---------|-------|
| `10.0.0.0/16` - `10.2.0.0/16` | data-sandbox account | Data Engineering |
| `10.3.0.0/16` - `10.6.0.0/16` | UK region | UK Team |
| `10.7.0.0/16` - `10.10.0.0/16` | IE region | IE Team |
| `10.11.0.0/16` - `10.14.0.0/16` | Other regions | Platform |
| `10.15.0.0/16` - `10.22.0.0/16` | **RESERVED** | Future use |
| `10.23.0.0/16` - `10.25.0.0/16` | preprod account | Platform |
| `10.26.0.0/16` - `10.28.0.0/16` | IE region | IE Team |
| `10.29.0.0/16` - `10.49.0.0/16` | **RESERVED** | Future use |
| `10.50.0.0/16` - `10.59.0.0/16` | **data-sandbox expansion** | Data Engineering |
| `10.60.0.0/16` - `10.99.0.0/16` | **RESERVED** | Future use |
| `10.100.0.0/16` - `10.199.0.0/16` | Production workloads | Platform |
| `10.200.0.0/16` - `10.253.0.0/16` | **RESERVED** | Future use |
| `10.254.0.0/16` | shared-infra | Platform |

### Best Practices

1. **Document all CIDR allocations** before provisioning new VPCs
2. **Use /16 blocks** for major deployments to allow room for growth
3. **Reserve contiguous blocks** for related workloads
4. **Avoid 10.1.0.0/16** - already used by us-staging (legacy)
5. **Avoid 172.16.0.0/12** - commonly used in on-premises networks
6. **Avoid 192.168.0.0/16** - commonly used for local networks

---

## Immediate Action: New Redpanda Cluster

### Recommendation

Create a new Redpanda BYOC cluster in **data-sandbox** with CIDR `10.50.0.0/16`:

1. **Delete existing Redpanda cluster** (if no critical data)
2. **Delete existing Redpanda network** via Redpanda Cloud console
3. **Create new network** with CIDR `10.50.0.0/16`
4. **Provision new cluster** on the new network
5. **Create TGW attachment** from new VPC to `tgw-0249a7fee2d516c33`
6. **Add route** in TGW route table: `10.50.0.0/16` → new attachment
7. **Add route** in Redpanda VPC: `10.23.0.0/16` → TGW (for chimera-dev access)

### Alternative: Deploy in preprod

If deploying Redpanda in preprod account instead:
- Use a /20 or smaller CIDR within preprod's allocation
- Simpler networking (same account as chimera-dev)
- May use VPC peering instead of TGW

---

## Appendix: VPC Attachments Detail

| Attachment ID | Type | Resource | Owner Account | Owner Name |
|---------------|------|----------|---------------|------------|
| tgw-attach-07d1304399250f5a8 | VPC | vpc-09df9f70e5f2f50f0 | 851725615284 | data-sandbox |
| tgw-attach-08d16d3b91e6caa4b | VPC | vpc-331d0955 | 092841053073 | us-staging |
| tgw-attach-0060b139401158282 | VPC | vpc-0c54bfe0171591ec3 | 533267194638 | preprod |
| tgw-attach-092f340f6608da5a7 | VPC | vpc-0ce9dfea631d5e12e | 533267194638 | preprod |
| tgw-attach-0092cc93158ea2a20 | VPC | vpc-09e018f421f8fb38c | 905418297396 | shared-infra |
| tgw-attach-00a4a8fcb7a8921fd | VPC | vpc-0b6781b30eeb3a2cc | 471112657116 | prod |
| tgw-attach-033888640cf3128e2 | VPC | vpc-2f60de56 | 703136292488 | us-primary |
| tgw-attach-0fc5ab5f5b3f1483f | VPC | vpc-08db0fd5e9ec5e82c | 905418297396 | shared-infra |
| tgw-attach-0fef779a51de6476c | VPC | vpc-1c5c5c7a | 695300896626 | us-orchestration |
| tgw-attach-025e51188a8d81375 | Peering | tgw-06fb2334755e7ab54 | 905418297396 | UK TGW |
| tgw-attach-047376f0b7013ee08 | Peering | tgw-05d8415935948b873 | 905418297396 | Other TGW |
| tgw-attach-0cbbfc16ab21bccb2 | Peering | tgw-04e8dc2200b70d8c5 | 905418297396 | IE TGW |
