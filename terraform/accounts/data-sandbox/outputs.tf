# terraform/accounts/data-sandbox/outputs.tf
# Outputs for Chimera Cross-Account Database Access Infrastructure

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS
# ==============================================================================

output "chimera_db_access_role_arn" {
  description = "ARN of the role that can access chimera database"
  value       = module.chimera_iam.chimera_db_access_role_arn
}

output "chimera_db_access_role_name" {
  description = "Name of the role that can access chimera database"
  value       = module.chimera_iam.chimera_db_access_role_name
}

# ==============================================================================
# DATABASE CONNECTION INFORMATION
# ==============================================================================

output "chimera_connection_info" {
  description = "Information needed to connect to chimera database"
  value = {
    role_arn          = module.chimera_iam.chimera_db_access_role_arn
    external_id       = var.chimera_external_id
    database_endpoint = var.chimera_db_endpoint
    database_name     = var.chimera_database_name
    database_user     = var.chimera_database_user
  }
  sensitive = true
}

# ==============================================================================
# USAGE GUIDE AND REFERENCES
# ==============================================================================

output "chimera_usage_guide" {
  description = "Instructions for using the chimera cross-account access"
  value       = <<-EOT
To use this infrastructure for chimera database access:

1. Assume the IAM role:
   aws sts assume-role --role-arn ${module.chimera_iam.chimera_db_access_role_arn} --role-session-name chimera-db-session --external-id ${var.chimera_external_id}

2. Use the returned credentials to connect to the database:
   Database: ${var.chimera_db_endpoint}:5432/${var.chimera_database_name}
   User: ${var.chimera_database_user}
   
For detailed documentation, see: docs/chimera-terraform-infrastructure.md
EOT
}

output "operations_reference" {
  description = "Reference information for operations and troubleshooting"
  value = {
    iam_role_arn       = module.chimera_iam.chimera_db_access_role_arn
    chimera_account_id = var.chimera_account_id
    database_endpoint  = var.chimera_db_endpoint
    environment        = var.environment
  }
}

output "estuary_setup_info" {
  description = "Information needed by Estuary for setup"
  value       = module.estuary_vpc.estuary_setup_info
}

output "estuary_cross_account_vpc_endpoint_role_arn" {
  description = "ARN of the Estuary cross-account VPC endpoint access role"
  value       = module.estuary_iam.estuary_cross_account_role_arn
}

output "estuary_cross_account_role_arn" {
  description = "ARN of the cross-account role for Estuary (from IAM module)"
  value       = module.estuary_iam.estuary_cross_account_role_arn
}

output "estuary_cross_account_role_name" {
  description = "Name of the cross-account role for Estuary (from IAM module)"
  value       = module.estuary_iam.estuary_cross_account_role_name
}

# ==============================================================================
# ESTUARY DATA-PLANE INTEGRATION OUTPUTS (FROM MODULES)
# ==============================================================================

# S3 Data Storage (from storage module)
output "estuary_data_bucket_name" {
  description = "Name of the S3 bucket for Estuary data storage"
  value       = module.estuary_storage.bucket_name
}

output "estuary_data_bucket_arn" {
  description = "ARN of the S3 bucket for Estuary data storage"
  value       = module.estuary_storage.bucket_arn
}

# OIDC Provider (from oidc module)
output "estuary_oidc_provider_arn" {
  description = "ARN of the Estuary OIDC provider for web identity federation"
  value       = module.estuary_oidc.provider_arn
}

output "estuary_oidc_provider_url" {
  description = "URL of the Estuary OIDC provider"
  value       = module.estuary_oidc.provider_url
}

# Web Identity Role (from iam module)
output "estuary_web_identity_role_arn" {
  description = "ARN of the Estuary web identity role"
  value       = module.estuary_iam.estuary_web_identity_role_arn
}

output "estuary_web_identity_role_name" {
  description = "Name of the Estuary web identity role"
  value       = module.estuary_iam.estuary_web_identity_role_name
}

# Comprehensive Estuary Integration Summary
output "estuary_complete_integration_info" {
  description = "Complete Estuary integration information including VPC and data storage"
  value = {
    # VPC Information (from vpc module)
    vpc_info               = module.estuary_vpc.estuary_setup_info
    cross_account_role_arn = module.estuary_iam.estuary_cross_account_role_arn

    # Data Storage Information (from storage module)
    data_bucket_name = module.estuary_storage.bucket_name
    data_bucket_arn  = module.estuary_storage.bucket_arn

    # OIDC Federation Information (from oidc module)
    oidc_provider_arn = module.estuary_oidc.provider_arn
    oidc_provider_url = module.estuary_oidc.provider_url

    # Web Identity Role (from iam module)
    web_identity_role_arn = module.estuary_iam.estuary_web_identity_role_arn

    # Configuration Details
    data_plane_user_arn = var.estuary_data_plane_user_arn
    flow_user_arn       = var.estuary_flow_user_arn
    external_id         = var.estuary_external_id
    region              = data.aws_region.current.name
    account_id          = data.aws_caller_identity.current.account_id
  }
}

# ==============================================================================
# VPC PEERING OUTPUTS
# ==============================================================================

output "vpc_peering_connection_id" {
  description = "ID of the VPC peering connection between Estuary VPC and Default VPC"
  value       = module.estuary_to_default_vpc_peering.vpc_peering_connection_id
}

output "vpc_peering_connection_status" {
  description = "Status of the VPC peering connection"
  value       = module.estuary_to_default_vpc_peering.vpc_peering_connection_status
}

output "vpc_peering_info" {
  description = "VPC peering information for Estuary to Default VPC connectivity"
  value = {
    peering_connection_id = module.estuary_to_default_vpc_peering.vpc_peering_connection_id
    peering_status        = module.estuary_to_default_vpc_peering.vpc_peering_connection_status
    estuary_vpc_id        = module.estuary_vpc.vpc_id
    estuary_vpc_cidr      = "10.0.0.0/16"
    default_vpc_id        = data.aws_vpc.default.id
    default_vpc_cidr      = data.aws_vpc.default.cidr_block
  }
}

# ==============================================================================
# CHIMERA ACCESS TEST EC2 OUTPUTS (Legacy - to be removed)
# ==============================================================================

output "chimera_access_test_instance_id" {
  description = "Instance ID of the Chimera access testing EC2"
  value       = aws_instance.chimera_access_test.id
}

output "chimera_access_test_private_ip" {
  description = "Private IP address of the Chimera access testing EC2"
  value       = aws_instance.chimera_access_test.private_ip
}

output "chimera_access_test_connection_info" {
  description = "Connection instructions for Chimera access testing EC2"
  value       = <<-EOT
  ================================================
  Chimera Access Testing EC2 Instance
  ================================================

  Instance ID: ${aws_instance.chimera_access_test.id}
  Private IP: ${aws_instance.chimera_access_test.private_ip}

  HOW TO CONNECT:
  ---------------
  Use AWS Systems Manager Session Manager:
    aws ssm start-session --target ${aws_instance.chimera_access_test.id}

  CLEANUP:
  --------
  To remove this testing infrastructure:
  1. Delete chimera_access_testing.tf
  2. Remove these outputs from outputs.tf
  3. Run: terraform plan && terraform apply
  EOT
}

# ==============================================================================
# CHIMERA JMETER EC2 OUTPUTS
# ==============================================================================

output "chimera_jmeter_instance_id" {
  description = "Instance ID of the Chimera JMeter EC2"
  value       = module.chimera_dev_ingest_dry_run.instance_id
}

output "chimera_jmeter_private_ip" {
  description = "Private IP address of the Chimera JMeter EC2"
  value       = module.chimera_dev_ingest_dry_run.instance_private_ip
}

output "chimera_jmeter_connection_info" {
  description = "Connection instructions for Chimera JMeter EC2"
  value       = <<-EOT

  ================================================
  Chimera JMeter Load Testing EC2 Instance
  ================================================

  Instance ID: ${module.chimera_dev_ingest_dry_run.instance_id}
  Private IP: ${module.chimera_dev_ingest_dry_run.instance_private_ip}
  Instance Type: ${var.jmeter_instance_type}
  AMI: Amazon Linux 2023

  HOW TO CONNECT:
  ---------------
  Use AWS Systems Manager Session Manager (no SSH key needed):

    aws ssm start-session --target ${module.chimera_dev_ingest_dry_run.instance_id}

  Or use the AWS Console:
  1. Go to EC2 > Instances
  2. Select instance: ${module.chimera_dev_ingest_dry_run.instance_id}
  3. Click "Connect" > "Session Manager" > "Connect"

  ONCE CONNECTED:
  ---------------
  1. Switch to ec2-user (if needed):
     sudo su - ec2-user

  2. Read the testing guide:
     cat ~/CHIMERA_TESTING_GUIDE.md

  3. Run the IAM auth connection test:
     ./test-chimera-connection.sh

  4. Test password auth (for JMeter):
     ./test-password-connection.sh

  CAPABILITIES:
  -------------
  ✓ Chimera database connectivity testing (IAM auth)
  ✓ Chimera database connectivity (password auth via Secrets Manager)
  ✓ JMeter 5.6.3 with PostgreSQL JDBC driver
  ✓ Network debugging tools (psql, telnet, nc, traceroute)
  ✓ Python 3 with boto3 and psycopg2

  DATABASE DETAILS:
  -----------------
  Endpoint: ${var.chimera_db_endpoint}
  Database: ${var.chimera_database_name}
  User (IAM): ${var.chimera_database_user}
  User (Password): ${var.jmeter_chimera_db_user}

  JMETER LOCATIONS:
  -----------------
  Installation: /opt/jmeter
  Binary: /usr/local/bin/jmeter
  Test scripts: ~/jmeter-tests/

  EOT
}

# ==============================================================================
# REDPANDA S3 INGESTION OUTPUTS
# ==============================================================================

output "redpanda_ingest_bucket_name" {
  description = "Name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_name
}

output "redpanda_ingest_bucket_arn" {
  description = "ARN of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_arn
}

output "redpanda_ingest_bucket_id" {
  description = "ID of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_id
}

output "redpanda_ingest_bucket_region" {
  description = "AWS region where the Redpanda ingestion bucket is located"
  value       = module.redpanda_ingest_bucket.bucket_region
}

output "redpanda_s3_user_arn" {
  description = "ARN of the IAM user for Redpanda S3 access"
  value       = module.redpanda_s3_ingest_user.user_arn
}

output "redpanda_s3_user_name" {
  description = "Name of the IAM user for Redpanda S3 access"
  value       = module.redpanda_s3_ingest_user.user_name
}

output "redpanda_s3_access_key_id_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the access key ID"
  value       = module.redpanda_s3_ingest_user.access_key_id_secret_arn
}

output "redpanda_s3_secret_access_key_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the secret access key"
  value       = module.redpanda_s3_ingest_user.secret_access_key_secret_arn
}

output "redpanda_s3_access_key_id_secret_name" {
  description = "Name of the Secrets Manager secret containing the access key ID"
  value       = module.redpanda_s3_ingest_user.access_key_id_secret_name
}

output "redpanda_s3_secret_access_key_secret_name" {
  description = "Name of the Secrets Manager secret containing the secret access key"
  value       = module.redpanda_s3_ingest_user.secret_access_key_secret_name
}

# ==============================================================================
# REDPANDA CDC TRANSIT GATEWAY OUTPUTS
# ==============================================================================

output "redpanda_cdc_tgw_attachment_id" {
  description = "Transit Gateway attachment ID for Redpanda CDC cluster VPC"
  value       = module.redpanda_cdc_transit_gateway.transit_gateway_attachment_id
}

output "redpanda_cdc_tgw_attachment_info" {
  description = "Information about the Redpanda CDC TGW attachment"
  value       = module.redpanda_cdc_transit_gateway.attachment_info
}
