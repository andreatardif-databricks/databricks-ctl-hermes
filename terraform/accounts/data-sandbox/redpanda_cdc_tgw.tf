# ==============================================================================
# TRANSIT GATEWAY - Redpanda CDC Cluster Network Access
# ==============================================================================
# This configuration attaches the new Redpanda CDC cluster VPC to the shared
# Transit Gateway, enabling network connectivity to chimera-dev database
# in the preprod account.
#
# Redpanda Cluster: redpanda-d4rimigoh6b6hpa1dvig
# VPC: vpc-0e8a897eeb7fd0142 (10.50.0.0/16)
# Network ID: d4rimhooh6b6hpa1dvh0
# ==============================================================================

locals {
  redpanda_cdc_vpc_id   = "vpc-0e8a897eeb7fd0142"
  redpanda_cdc_vpc_cidr = "10.50.0.0/16"

  # Private subnets for TGW attachment (one per AZ for redundancy)
  # These are subnets with MapPublicIpOnLaunch=false
  redpanda_cdc_tgw_subnet_ids = [
    "subnet-090ac57ea49b2b133", # us-east-1a (10.50.0.0/24)
    "subnet-0a18e704d42f5a912", # us-east-1b (10.50.12.0/24)
    "subnet-0c5b7f48d1bf5d500", # us-east-1c (10.50.14.0/24)
  ]

  # All private subnet route tables where chimera-dev route should be added
  # These route tables are associated with private subnets in the Redpanda VPC
  redpanda_cdc_route_table_ids = [
    "rtb-0c1ea6355ea750936", # subnet-090ac57ea49b2b133 (us-east-1a)
    "rtb-04ef446a8e6ebc15b", # subnet-008d1310daada838b (us-east-1a)
    "rtb-0434e8b821f3cab2b", # subnet-0a18e704d42f5a912 (us-east-1b)
    "rtb-02664f1323c1035ca", # subnet-02b59e291d1bd5867 (us-east-1b)
    "rtb-0868b4fd7a3e5ade1", # subnet-0c5b7f48d1bf5d500 (us-east-1c)
    "rtb-0e2e076138fdb6cd6", # subnet-01c355ea52b84469e (us-east-1c)
    "rtb-083e8890a7da83695", # subnet-0e98f3d21341097e3 (us-east-1d)
    "rtb-0ddbf668d3678750d", # subnet-08b64d03ac8b8a938 (us-east-1d)
    "rtb-0b9573ed110cb211b", # subnet-09edd941db86a435f (us-east-1f)
    "rtb-0bf8813f914fc7561", # subnet-04f83b932b51c0c4e (us-east-1f)
  ]
}

# ------------------------------------------------------------------------------
# TRANSIT GATEWAY MODULE
# ------------------------------------------------------------------------------
# Using the existing transit_gateway module for consistency with chimera_transit_gateway
module "redpanda_cdc_transit_gateway" {
  source = "../../modules/networking/transit_gateway"

  project_name = var.project_name
  environment  = "${var.environment}-redpanda-cdc"

  # Existing Transit Gateway (owned by shared-infra account)
  transit_gateway_id = "tgw-0249a7fee2d516c33"

  # Transit Gateway Route Table (managed by shared-infra account)
  # Set to null - shared-infra manages route table associations centrally
  transit_gateway_route_table_id = null

  # VPC Configuration
  vpc_id          = local.redpanda_cdc_vpc_id
  subnet_ids      = local.redpanda_cdc_tgw_subnet_ids
  route_table_ids = local.redpanda_cdc_route_table_ids

  # Chimera Network CIDRs (route to chimera-dev)
  chimera_dev_cidr = "10.23.0.0/16"

  # Only enable dev for now (staging can be added later if needed)
  enable_chimera_stg_route = false

  common_tags = merge(var.common_tags, {
    RedpandaClusterId = "d4rimigoh6b6hpa1dvig"
    RedpandaNetworkId = "d4rimhooh6b6hpa1dvh0"
    VpcCidr           = local.redpanda_cdc_vpc_cidr
    Purpose           = "chimera-dev-database-access"
  })
}
