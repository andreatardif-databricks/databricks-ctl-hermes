/**
 * # Redpanda Network Module
 *
 * This module creates a Redpanda Cloud network. Networks define the cloud provider,
 * region, and networking configuration for Redpanda clusters.
 *
 * ## Usage
 *
 * ### Basic Dedicated Cluster Network
 *
 * ```hcl
 * module "redpanda_network" {
 *   source = "../../modules/orchestration/redpanda/network"
 *
 *   name              = "production-network"
 *   resource_group_id = module.redpanda_rg.id
 *   cloud_provider    = "aws"
 *   region            = "us-west-2"
 *   cluster_type      = "dedicated"
 *   cidr_block        = "10.0.0.0/20"
 *
 *   timeouts = {
 *     create = "20m"
 *     delete = "20m"
 *   }
 * }
 * ```
 *
 * ### BYOVPC Network (AWS)
 *
 * ```hcl
 * module "redpanda_network_byovpc" {
 *   source = "../../modules/orchestration/redpanda/network"
 *
 *   name              = "byovpc-network"
 *   resource_group_id = module.redpanda_rg.id
 *   cloud_provider    = "aws"
 *   region            = "us-east-1"
 *   cluster_type      = "byoc"
 *
 *   customer_managed_resources = {
 *     aws = {
 *       vpc_arn                = "arn:aws:ec2:us-east-1:123456789012:vpc/vpc-xxxxx"
 *       private_subnet_arns    = ["arn:aws:ec2:..."]
 *       dynamodb_table_arn     = "arn:aws:dynamodb:..."
 *       management_bucket_arn  = "arn:aws:s3:::..."
 *     }
 *   }
 * }
 * ```
 */

# Dedicated network (uses cidr_block)
resource "redpanda_network" "dedicated" {
  count = var.customer_managed_resources == null ? 1 : 0

  name              = var.name
  resource_group_id = var.resource_group_id
  cloud_provider    = var.cloud_provider
  region            = var.region
  cluster_type      = var.cluster_type
  cidr_block        = var.cidr_block
  timeouts          = var.timeouts
}

# BYOC/BYOVPC network (uses customer_managed_resources)
resource "redpanda_network" "byoc" {
  count = var.customer_managed_resources != null ? 1 : 0

  name                       = var.name
  resource_group_id          = var.resource_group_id
  cloud_provider             = var.cloud_provider
  region                     = var.region
  cluster_type               = var.cluster_type
  customer_managed_resources = var.customer_managed_resources
  timeouts                   = var.timeouts
}
