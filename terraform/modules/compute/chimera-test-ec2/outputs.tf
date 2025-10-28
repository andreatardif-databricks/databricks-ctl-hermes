# ==============================================================================
# CHIMERA TEST EC2 MODULE OUTPUTS
# ==============================================================================

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.chimera_test.id
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance"
  value       = aws_instance.chimera_test.private_ip
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance (if in public subnet)"
  value       = aws_instance.chimera_test.public_ip
}

output "security_group_id" {
  description = "ID of the security group"
  value       = aws_security_group.chimera_test_ec2.id
}

output "iam_role_arn" {
  description = "ARN of the IAM role"
  value       = aws_iam_role.chimera_test_ec2.arn
}

output "iam_role_name" {
  description = "Name of the IAM role"
  value       = aws_iam_role.chimera_test_ec2.name
}

output "ssh_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh -i ~/.ssh/${var.key_name}.pem ec2-user@${aws_instance.chimera_test.private_ip}"
}

output "ssm_connect_command" {
  description = "AWS SSM command to connect to the instance (alternative to SSH)"
  value       = "aws ssm start-session --target ${aws_instance.chimera_test.id}"
}

output "testing_script_location" {
  description = "Location of the Chimera testing script on the EC2 instance"
  value       = "/home/ec2-user/test-chimera-connection.sh"
}
