# ==============================================================================
# EC2 INSTANCE - Flexible Configuration Module
# ==============================================================================
# This module creates an EC2 instance with flexible configuration options
# Supports multiple use cases: JMeter, database testing, bastion hosts, etc.

# Data source for latest Amazon Linux 2023 AMI (default)
# Note: We explicitly exclude "minimal" images because they don't include SSM agent
data "aws_ami" "amazon_linux_2023" {
  count = !local.use_custom_ami ? 1 : 0

  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-kernel-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Data source for custom AMI (if ami_filter is provided)
data "aws_ami" "custom" {
  count = var.ami_filter != null ? 1 : 0

  most_recent = true
  owners      = var.ami_filter.owners

  dynamic "filter" {
    for_each = var.ami_filter.filters
    content {
      name   = filter.value.name
      values = filter.value.values
    }
  }
}

# EC2 instance
resource "aws_instance" "this" {
  ami                         = local.ami_id
  instance_type               = var.instance_type
  key_name                    = var.key_name
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = local.security_group_ids
  iam_instance_profile        = local.iam_instance_profile
  associate_public_ip_address = var.associate_public_ip
  monitoring                  = var.enable_detailed_monitoring
  ebs_optimized               = var.ebs_optimized
  disable_api_termination     = var.disable_api_termination

  # User data
  user_data                   = local.user_data
  user_data_replace_on_change = var.user_data_replace_on_change

  # Root volume configuration
  root_block_device {
    volume_size           = var.root_volume_size
    volume_type           = var.root_volume_type
    encrypted             = var.root_volume_encrypted
    kms_key_id            = var.root_volume_kms_key_id
    delete_on_termination = true

    tags = merge(
      local.instance_tags,
      {
        Name = "${local.instance_name_prefix}-root-volume"
      }
    )
  }

  # Metadata options for enhanced security
  metadata_options {
    http_endpoint               = var.instance_metadata_options.http_endpoint
    http_tokens                 = var.instance_metadata_options.http_tokens
    http_put_response_hop_limit = var.instance_metadata_options.http_put_response_hop_limit
    instance_metadata_tags      = var.instance_metadata_options.instance_metadata_tags
  }

  tags = local.instance_tags

  lifecycle {
    ignore_changes = [
      ami,
    ]
  }
}
