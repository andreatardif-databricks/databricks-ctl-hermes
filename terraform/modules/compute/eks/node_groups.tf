# ==============================================================================
# EKS MANAGED NODE GROUPS
# ==============================================================================

# Launch template for node groups (provides more control over EC2 instances)
resource "aws_launch_template" "node_group" {
  for_each = var.node_groups

  name_prefix = "${var.project_name}-${var.environment}-eks-${each.key}-"
  description = "Launch template for ${var.project_name}-${var.environment}-eks-${each.key} node group"

  # User data for node initialization (optional - EKS handles most of this)
  # user_data = base64encode(templatefile("${path.module}/user_data.sh", {
  #   cluster_name = aws_eks_cluster.this.name
  # }))

  # Monitoring
  monitoring {
    enabled = true
  }

  # Network interfaces configuration
  network_interfaces {
    associate_public_ip_address = false
    delete_on_termination       = true
    security_groups             = [aws_security_group.node.id]
  }

  # Metadata options (IMDSv2 required for security)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # Require IMDSv2
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  # Block device mapping for root volume
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = each.value.disk_size
      volume_type           = "gp3"
      delete_on_termination = true
      encrypted             = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge(
      var.common_tags,
      {
        Name = "${var.project_name}-${var.environment}-eks-${each.key}-node"
      }
    )
  }

  tag_specifications {
    resource_type = "volume"
    tags = merge(
      var.common_tags,
      {
        Name = "${var.project_name}-${var.environment}-eks-${each.key}-volume"
      }
    )
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-${var.environment}-eks-${each.key}-lt"
    }
  )
}

# EKS Managed Node Groups
resource "aws_eks_node_group" "this" {
  for_each = var.node_groups

  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.project_name}-${var.environment}-${each.key}"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = var.subnet_ids

  # Scaling configuration
  scaling_config {
    desired_size = each.value.desired_size
    max_size     = each.value.max_size
    min_size     = each.value.min_size
  }

  # Update configuration - how many nodes can be unavailable during updates
  update_config {
    max_unavailable_percentage = 33 # Allow 1/3 of nodes to be updated at once
  }

  # Instance types
  instance_types = each.value.instance_types
  capacity_type  = each.value.capacity_type # ON_DEMAND or SPOT
  ami_type       = var.node_group_ami_type

  # Use launch template
  launch_template {
    id      = aws_launch_template.node_group[each.key].id
    version = "$Latest"
  }

  # Kubernetes labels
  labels = merge(
    each.value.labels,
    {
      "node-group" = each.key
      "managed-by" = "terraform"
    }
  )

  # Kubernetes taints
  dynamic "taint" {
    for_each = each.value.taints
    content {
      key    = taint.value.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  # Ensure IAM roles exist before creation and cluster is deleted after node groups
  depends_on = [
    aws_eks_cluster.this,
    aws_iam_role_policy_attachment.node_worker_policy,
    aws_iam_role_policy_attachment.node_cni_policy,
    aws_iam_role_policy_attachment.node_ecr_read_only,
    aws_iam_role_policy_attachment.node_ssm,
  ]

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-${var.environment}-eks-${each.key}-ng"
      # Required for cluster autoscaler
      "k8s.io/cluster-autoscaler/${var.project_name}-${var.environment}-eks" = "owned"
      "k8s.io/cluster-autoscaler/enabled"                                    = "true"
    }
  )

  # Allow external changes without Terraform plan difference
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}
