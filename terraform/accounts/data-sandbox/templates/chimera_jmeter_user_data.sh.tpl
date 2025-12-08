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

# ==============================================================================
# TEST SCRIPTS
# ==============================================================================
%{ if enable_password_auth ~}
echo "Creating database test script..."

# Combined test script for password auth
cat > /home/ec2-user/test-db-connection.sh << 'TESTSCRIPT_EOF'
#!/bin/bash
set -e
SECRET_NAME="${password_auth_secret_name}"
AWS_REGION="${aws_region}"
DB_ENDPOINT="${chimera_db_endpoint}"

echo "Testing Database Connection (Password Auth)"
echo "==========================================="
SECRET=$(aws secretsmanager get-secret-value --secret-id "$SECRET_NAME" --region "$AWS_REGION" --query 'SecretString' --output text)
DB_USER=$(echo "$SECRET" | jq -r '.username')
DB_PASS=$(echo "$SECRET" | jq -r '.password')
DB_NAME=$(echo "$SECRET" | jq -r '.dbname')

export PGPASSWORD="$DB_PASS"
psql "host=$DB_ENDPOINT port=5432 dbname=$DB_NAME user=$DB_USER sslmode=require" -c "SELECT version();"
echo "SUCCESS: Connected to $DB_NAME as $DB_USER"
TESTSCRIPT_EOF

chmod +x /home/ec2-user/test-db-connection.sh
chown ec2-user:ec2-user /home/ec2-user/test-db-connection.sh
%{ endif ~}

# ==============================================================================
# IAM AUTH TEST SCRIPT
# ==============================================================================
echo "Creating IAM auth test script..."
cat > /home/ec2-user/test-iam-connection.sh << 'IAMSCRIPT_EOF'
#!/bin/bash
set -e
CHIMERA_ACCOUNT_ID="${chimera_account_id}"
CHIMERA_DB_ENDPOINT="${chimera_db_endpoint}"
CHIMERA_DB_NAME="${chimera_db_name}"
CHIMERA_DB_USER="${chimera_db_user}"
CHIMERA_EXTERNAL_ID="${chimera_external_id}"
CROSS_ACCOUNT_ROLE_ARN="${cross_account_role_arn}"
AWS_REGION="${aws_region}"

echo "Testing IAM Database Authentication"
echo "===================================="

# Assume cross-account role
echo "1. Assuming cross-account role..."
CREDS=$(aws sts assume-role --role-arn $CROSS_ACCOUNT_ROLE_ARN --role-session-name chimera-test --external-id $CHIMERA_EXTERNAL_ID --region $AWS_REGION)
export AWS_ACCESS_KEY_ID=$(echo $CREDS | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $CREDS | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $CREDS | jq -r '.Credentials.SessionToken')

# Generate auth token
echo "2. Generating RDS auth token..."
AUTH_TOKEN=$(aws rds generate-db-auth-token --hostname $CHIMERA_DB_ENDPOINT --port 5432 --username $CHIMERA_DB_USER --region $AWS_REGION)

# Test connection
echo "3. Connecting to database..."
export PGPASSWORD="$AUTH_TOKEN"
psql "host=$CHIMERA_DB_ENDPOINT port=5432 dbname=$CHIMERA_DB_NAME user=$CHIMERA_DB_USER sslmode=require" -c "SELECT version();"
echo "SUCCESS: Connected to $CHIMERA_DB_NAME as $CHIMERA_DB_USER"
IAMSCRIPT_EOF

chmod +x /home/ec2-user/test-iam-connection.sh
chown ec2-user:ec2-user /home/ec2-user/test-iam-connection.sh

# ==============================================================================
# README & MOTD
# ==============================================================================
cat > /home/ec2-user/README.txt << 'README_EOF'
Chimera JMeter Load Testing Instance
====================================

Quick Start:
%{ if enable_password_auth ~}
- Test password auth: ./test-db-connection.sh
%{ endif ~}
- Test IAM auth: ./test-iam-connection.sh

Configuration:
- DB Endpoint: ${chimera_db_endpoint}
- DB Name: ${chimera_db_name}
- IAM User: ${chimera_db_user}
%{ if enable_password_auth ~}
- Password User: ${password_auth_db_user}
- Secret: ${password_auth_secret_name}
%{ endif ~}

Tools Installed:
- PostgreSQL 15 client (psql)
%{ if install_jmeter ~}
- JMeter 5.6.3 (/opt/jmeter)
%{ endif ~}
- AWS CLI, Python 3 (boto3, psycopg2)
- Network tools (nc, telnet, traceroute)

Troubleshooting:
- User-data log: sudo cat /var/log/user-data.log
- Test network: nc -zv ${chimera_db_endpoint} 5432
- Check IAM: aws sts get-caller-identity
README_EOF

chown ec2-user:ec2-user /home/ec2-user/README.txt

cat > /etc/motd << 'MOTD_EOF'
═══════════════════════════════════════════════════
  Chimera JMeter Load Testing Instance
═══════════════════════════════════════════════════

Quick Start:
  $ cat ~/README.txt
%{ if enable_password_auth ~}
  $ ~/test-db-connection.sh
%{ endif ~}
  $ ~/test-iam-connection.sh

MOTD_EOF

echo "==================================================================="
echo "Setup Complete!"
echo "==================================================================="
echo "See ~/README.txt for usage instructions"
echo "Log: /var/log/user-data.log"
echo "==================================================================="
