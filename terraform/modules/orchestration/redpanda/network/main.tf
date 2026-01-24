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

resource "redpanda_network" "this" {
  name              = var.name
  resource_group_id = var.resource_group_id
  cloud_provider    = var.cloud_provider
  region            = var.region
  cluster_type      = var.cluster_type
  cidr_block        = var.cidr_block

  # Customer managed resources for BYOC/BYOVPC
  dynamic "customer_managed_resources" {
    for_each = var.customer_managed_resources != null ? [var.customer_managed_resources] : []
    content {
      dynamic "aws" {
        for_each = customer_managed_resources.value.aws != null ? [customer_managed_resources.value.aws] : []
        content {
          dynamodb_table {
            arn = aws.value.dynamodb_table_arn
          }
          management_bucket {
            arn = aws.value.management_bucket_arn
          }
          private_subnets {
            arns = aws.value.private_subnet_arns
          }
          vpc {
            arn = aws.value.vpc_arn
          }
        }
      }

      dynamic "gcp" {
        for_each = customer_managed_resources.value.gcp != null ? [customer_managed_resources.value.gcp] : []
        content {
          network_name       = gcp.value.network_name
          network_project_id = gcp.value.network_project_id
          management_bucket {
            name = gcp.value.management_bucket_name
          }
        }
      }
    }
  }

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = timeouts.value.create
      delete = timeouts.value.delete
    }
  }
}
