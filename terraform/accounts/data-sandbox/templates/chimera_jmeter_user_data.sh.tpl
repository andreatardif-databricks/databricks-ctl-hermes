#!/bin/bash
# ==============================================================================
# USER DATA SCRIPT FOR CHIMERA JMETER EC2
# ==============================================================================
# This script runs on first boot and installs all necessary tools for
# testing Chimera database connectivity and JMeter load testing
#
# Template Variables:
#   - project_name, environment, aws_region
#   - chimera_account_id, chimera_environment
#   - chimera_db_endpoint, chimera_db_name, chimera_db_user
#   - chimera_external_id, cross_account_role_arn
#   - enable_password_auth, password_auth_secret_name, password_auth_db_user
#   - install_jmeter

set -e

# Logging
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "==================================================================="
echo "Starting Chimera JMeter EC2 Setup"
echo "==================================================================="
echo "Project: ${project_name}"
echo "Environment: ${environment}"
echo "Timestamp: $(date)"

# ==============================================================================
# CRITICAL: Enable and Start SSM Agent (Required for Amazon Linux 2023)
# ==============================================================================
echo "Enabling and starting SSM Agent..."
systemctl enable amazon-ssm-agent.service
systemctl start amazon-ssm-agent.service

# Configure systemd dependencies to prevent cloud-init conflicts
echo "Configuring SSM Agent systemd dependencies..."
mkdir -p /etc/systemd/system/amazon-ssm-agent.service.d
cat <<'EOF' > /etc/systemd/system/amazon-ssm-agent.service.d/00-override.conf
[Unit]
Wants=network-online.target
After=network-online.target nss-lookup.target cloud-init.target
DefaultDependencies=no
ConditionFileIsExecutable=/usr/bin/amazon-ssm-agent
EOF

systemctl daemon-reload

# Verify SSM agent is running
echo "Verifying SSM Agent status..."
systemctl status amazon-ssm-agent --no-pager || true

# Wait 10 seconds to ensure SSM agent starts before package installations
echo "Waiting for SSM agent to initialize..."
sleep 10

echo "SSM Agent configuration complete"
echo "==================================================================="

# Update system packages
echo "Updating system packages..."
dnf update -y

# Install PostgreSQL 15 client
echo "Installing PostgreSQL 15 client..."
dnf install -y postgresql15

# Install network debugging tools
echo "Installing network debugging tools..."
dnf install -y \
    telnet \
    nc \
    bind-utils \
    traceroute \
    tcpdump \
    wget \
    jq

# Install curl (replacing curl-minimal if needed)
echo "Installing curl..."
dnf install -y curl --allowerasing

# Install Python and pip (for potential scripting)
echo "Installing Python tools..."
dnf install -y python3 python3-pip

# Install psycopg2 for Python PostgreSQL access
pip3 install psycopg2-binary boto3

# ==============================================================================
# JMETER INSTALLATION (conditional)
# ==============================================================================
%{ if install_jmeter ~}
JMETER_VERSION="5.6.3"
echo "Installing Apache JMeter $${JMETER_VERSION}..."

# Install Java
dnf install -y java-11-amazon-corretto

# Set Java home
export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto
echo "export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto" >> /etc/profile.d/java.sh
echo 'export PATH=$JAVA_HOME/bin:$PATH' >> /etc/profile.d/java.sh

cd /opt
wget https://archive.apache.org/dist/jmeter/binaries/apache-jmeter-$${JMETER_VERSION}.tgz
tar -xzf apache-jmeter-$${JMETER_VERSION}.tgz
ln -s apache-jmeter-$${JMETER_VERSION} jmeter
rm apache-jmeter-$${JMETER_VERSION}.tgz

# Download PostgreSQL JDBC driver
echo "Downloading PostgreSQL JDBC driver..."
cd /opt/jmeter/lib
wget https://jdbc.postgresql.org/download/postgresql-42.7.4.jar

# Create JMeter bin symlinks
ln -sf /opt/jmeter/bin/jmeter /usr/local/bin/jmeter
ln -sf /opt/jmeter/bin/jmeter-server /usr/local/bin/jmeter-server

# Set permissions
chown -R ec2-user:ec2-user /opt/jmeter
chmod +x /opt/jmeter/bin/*.sh

# Create working directory
mkdir -p /home/ec2-user/jmeter-tests
chown ec2-user:ec2-user /home/ec2-user/jmeter-tests

echo "JMeter installation complete"
%{ endif ~}

echo "==================================================================="
echo "Setup Complete!"
echo "==================================================================="
