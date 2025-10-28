# ==============================================================================
# OUTPUTS - EC2 Instance Module
# ==============================================================================

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.this.id
}

output "instance_arn" {
  description = "ARN of the EC2 instance"
  value       = aws_instance.this.arn
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance (if applicable)"
  value       = aws_instance.this.public_ip
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance"
  value       = aws_instance.this.private_ip
}

output "instance_public_dns" {
  description = "Public DNS name of the EC2 instance (if applicable)"
  value       = aws_instance.this.public_dns
}

output "instance_private_dns" {
  description = "Private DNS name of the EC2 instance"
  value       = aws_instance.this.private_dns
}

output "instance_state" {
  description = "State of the EC2 instance"
  value       = aws_instance.this.instance_state
}

output "security_group_id" {
  description = "ID of the security group attached to the EC2 instance (if created by module)"
  value       = var.create_security_group ? aws_security_group.this[0].id : null
}

output "security_group_ids" {
  description = "List of all security group IDs attached to the EC2 instance"
  value       = local.security_group_ids
}

output "iam_role_name" {
  description = "Name of the IAM role (if created by module)"
  value       = var.create_iam_instance_profile ? aws_iam_role.this[0].name : null
}

output "iam_role_arn" {
  description = "ARN of the IAM role (if created by module)"
  value       = var.create_iam_instance_profile ? aws_iam_role.this[0].arn : null
}

output "iam_instance_profile_name" {
  description = "Name of the IAM instance profile (if created by module)"
  value       = var.create_iam_instance_profile ? aws_iam_instance_profile.this[0].name : null
}

output "iam_instance_profile_arn" {
  description = "ARN of the IAM instance profile"
  value       = var.create_iam_instance_profile ? aws_iam_instance_profile.this[0].arn : local.iam_instance_profile
}

output "availability_zone" {
  description = "Availability zone of the EC2 instance"
  value       = aws_instance.this.availability_zone
}

output "subnet_id" {
  description = "Subnet ID where the EC2 instance is deployed"
  value       = aws_instance.this.subnet_id
}

output "vpc_id" {
  description = "VPC ID where the EC2 instance is deployed"
  value       = var.vpc_id
}

output "ami_id" {
  description = "AMI ID used for the EC2 instance"
  value       = aws_instance.this.ami
}

output "instance_type" {
  description = "Instance type of the EC2 instance"
  value       = aws_instance.this.instance_type
}

output "key_name" {
  description = "Key pair name used for the EC2 instance"
  value       = aws_instance.this.key_name
}

# Convenience outputs for common connection methods
output "ssh_connection_command" {
  description = "SSH command to connect to the instance (if public IP and key exist)"
  value       = var.key_name != null && aws_instance.this.public_ip != null ? "ssh -i ~/.ssh/${var.key_name}.pem ec2-user@${aws_instance.this.public_ip}" : "N/A - No public IP or key pair configured"
}

output "ssm_session_command" {
  description = "AWS Systems Manager Session Manager command to connect (if SSM is enabled)"
  value       = var.enable_ssm ? "aws ssm start-session --target ${aws_instance.this.id}" : "N/A - SSM not enabled"
}

# Full instance details
output "instance" {
  description = "Full EC2 instance object for advanced use cases"
  value       = aws_instance.this
  sensitive   = false
}
