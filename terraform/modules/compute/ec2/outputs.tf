# ==============================================================================
# OUTPUTS - EC2 JMeter Instance
# ==============================================================================

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.jmeter.id
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.jmeter.public_ip
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance"
  value       = aws_instance.jmeter.private_ip
}

output "security_group_id" {
  description = "ID of the security group attached to the EC2 instance"
  value       = aws_security_group.jmeter_ec2.id
}

output "ssh_connection_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh -i ~/.ssh/${var.key_name}.pem ec2-user@${aws_instance.jmeter.public_ip}"
}

output "ssm_session_command" {
  description = "AWS Systems Manager Session Manager command to connect"
  value       = "aws ssm start-session --target ${aws_instance.jmeter.id} --profile data-sandbox-sso-administrator-access"
}

output "jmeter_info" {
  description = "Information about JMeter installation and usage"
  value = {
    jmeter_path         = "/opt/jmeter/bin/jmeter"
    jmeter_version      = "5.6.3"
    jdbc_driver         = "/opt/jmeter/lib/postgresql-42.7.4.jar"
    test_scripts_dir    = "/home/ec2-user/jmeter-tests"
    connection_string   = "jdbc:postgresql://${var.rds_endpoint}:${var.rds_port}/${var.rds_database_name}"
  }
}
