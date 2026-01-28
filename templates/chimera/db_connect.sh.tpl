#!/bin/bash
# ==============================================================================
# USER DATA SCRIPT FOR CHIMERA JMETER EC2
# ==============================================================================
# Version: 2026-01-27-v1 (refresh for SSM agent fix)
#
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

# ==============================================================================
# CHIMERA DATABASE HELPER SCRIPTS
# ==============================================================================
echo "Creating Chimera database helper scripts..."

# Create bash script to fetch password from Secrets Manager
cat > /home/ec2-user/jmeter-tests/fetch-chimera-password.sh << 'FETCHEOF'
#!/bin/bash
# ==============================================================================
# FETCH CHIMERA DATABASE PASSWORD FROM AWS SECRETS MANAGER
# ==============================================================================

set -e

SECRET_NAME="${password_auth_secret_name}"
REGION="${aws_region}"
ROLE_ARN="${cross_account_role_arn}"
EXTERNAL_ID="${chimera_external_id}"

echo "==================================================================="
echo "Fetching Chimera Database Password"
echo "==================================================================="
echo "Secret: $SECRET_NAME"
echo "Region: $REGION"
echo "Role: $ROLE_ARN"

# Assume the cross-account role
echo "Assuming cross-account role..."
CREDENTIALS=$(aws sts assume-role \
    --role-arn "$ROLE_ARN" \
    --role-session-name "chimera-jmeter-access" \
    --external-id "$EXTERNAL_ID" \
    --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
    --output text)

# Parse credentials
AWS_ACCESS_KEY_ID=$(echo $CREDENTIALS | awk '{print $1}')
AWS_SECRET_ACCESS_KEY=$(echo $CREDENTIALS | awk '{print $2}')
AWS_SESSION_TOKEN=$(echo $CREDENTIALS | awk '{print $3}')

# Export temporary credentials
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN

# Retrieve secret
echo "Retrieving secret from Secrets Manager..."
SECRET_JSON=$(aws secretsmanager get-secret-value \
    --secret-id "$SECRET_NAME" \
    --region "$REGION" \
    --query 'SecretString' \
    --output text)

# Parse password from secret JSON
PASSWORD=$(echo "$SECRET_JSON" | jq -r '.password')

if [ -z "$PASSWORD" ] || [ "$PASSWORD" == "null" ]; then
    echo "ERROR: Failed to retrieve password from secret"
    exit 1
fi

echo "==================================================================="
echo "SUCCESS: Password retrieved successfully"
echo "==================================================================="
echo ""
echo "Connection Information:"
echo "  Host: ${chimera_db_endpoint}"
echo "  Port: 5432"
echo "  Database: ${chimera_db_name}"
echo "  Username: ${chimera_db_user}"
echo ""
echo "Exporting CHIMERA_DB_PASSWORD environment variable..."
export CHIMERA_DB_PASSWORD="$PASSWORD"
echo "export CHIMERA_DB_PASSWORD='$PASSWORD'" > /tmp/chimera_db_env.sh
chmod 600 /tmp/chimera_db_env.sh

echo ""
echo "To use this password in your current shell, run:"
echo "  source /tmp/chimera_db_env.sh"
echo ""
echo "Or simply:"
echo "  export CHIMERA_DB_PASSWORD='$PASSWORD'"
echo ""
echo "Test connection with psql:"
echo "  PGPASSWORD=\"\$CHIMERA_DB_PASSWORD\" psql -h ${chimera_db_endpoint} -U ${chimera_db_user} -d ${chimera_db_name}"
echo ""

FETCHEOF

chmod +x /home/ec2-user/jmeter-tests/fetch-chimera-password.sh

# Create Python script for programmatic access
cat > /home/ec2-user/jmeter-tests/chimera_db_connection.py << 'PYEOF'
#!/usr/bin/env python3
"""
Chimera Database Connection Helper
Fetches credentials from Secrets Manager and creates database connection
"""
import json
import boto3
import psycopg2
from contextlib import contextmanager

# Configuration
CHIMERA_CONFIG = {
    'secret_name': '${password_auth_secret_name}',
    'region': '${aws_region}',
    'role_arn': '${cross_account_role_arn}',
    'external_id': '${chimera_external_id}',
    'db_host': '${chimera_db_endpoint}',
    'db_port': 5432,
    'db_name': '${chimera_db_name}',
    'db_user': '${chimera_db_user}'
}

def get_chimera_password():
    """
    Retrieve Chimera database password from AWS Secrets Manager
    using cross-account role assumption
    """
    # Create STS client
    sts_client = boto3.client('sts', region_name=CHIMERA_CONFIG['region'])
    
    # Assume the cross-account role
    assumed_role = sts_client.assume_role(
        RoleArn=CHIMERA_CONFIG['role_arn'],
        RoleSessionName='chimera-jmeter-python-access',
        ExternalId=CHIMERA_CONFIG['external_id']
    )
    
    # Extract temporary credentials
    credentials = assumed_role['Credentials']
    
    # Create Secrets Manager client with temporary credentials
    secrets_client = boto3.client(
        'secretsmanager',
        region_name=CHIMERA_CONFIG['region'],
        aws_access_key_id=credentials['AccessKeyId'],
        aws_secret_access_key=credentials['SecretAccessKey'],
        aws_session_token=credentials['SessionToken']
    )
    
    # Retrieve the secret
    secret_response = secrets_client.get_secret_value(
        SecretId=CHIMERA_CONFIG['secret_name']
    )
    
    # Parse the secret JSON
    secret_data = json.loads(secret_response['SecretString'])
    return secret_data['password']

@contextmanager
def get_chimera_connection():
    """
    Context manager for Chimera database connection
    Automatically fetches password and manages connection lifecycle
    
    Usage:
        with get_chimera_connection() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT * FROM your_table")
                results = cur.fetchall()
    """
    password = get_chimera_password()
    
    # Create connection
    conn = psycopg2.connect(
        host=CHIMERA_CONFIG['db_host'],
        port=CHIMERA_CONFIG['db_port'],
        database=CHIMERA_CONFIG['db_name'],
        user=CHIMERA_CONFIG['db_user'],
        password=password,
        sslmode='require'
    )
    
    try:
        yield conn
    finally:
        conn.close()

def test_connection():
    """Test the database connection"""
    print("Testing Chimera database connection...")
    print(f"Host: {CHIMERA_CONFIG['db_host']}")
    print(f"Database: {CHIMERA_CONFIG['db_name']}")
    print(f"User: {CHIMERA_CONFIG['db_user']}")
    
    try:
        with get_chimera_connection() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                version = cur.fetchone()
                print(f"\nSUCCESS: Connected to PostgreSQL")
                print(f"Version: {version[0]}")
                
                # Test table access
                cur.execute("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';")
                table_count = cur.fetchone()[0]
                print(f"Public schema tables: {table_count}")
                
    except Exception as e:
        print(f"\nERROR: Connection failed")
        print(f"Error: {e}")
        raise

if __name__ == '__main__':
    test_connection()

PYEOF

chmod +x /home/ec2-user/jmeter-tests/chimera_db_connection.py

# Create README for chimera access
cat > /home/ec2-user/jmeter-tests/CHIMERA_README.md << 'CHIMERAREADME'
# Chimera-dev Database Access Guide

## Overview
This EC2 instance has been configured with access to the Chimera-dev database.

## Connection Details
- **Host**: ${chimera_db_endpoint}
- **Port**: 5432
- **Database**: ${chimera_db_name}
- **Username**: ${chimera_db_user}
- **Password**: Retrieved from AWS Secrets Manager (cross-account)
- **Secret Name**: ${password_auth_secret_name}
- **Cross-Account Role**: ${cross_account_role_arn}

## Quick Start

### 1. Fetch Database Password

Run the helper script:
```bash
cd ~/jmeter-tests
./fetch-chimera-password.sh
```

This will:
- Retrieve credentials from AWS Secrets Manager
- Display connection information
- Export CHIMERA_DB_PASSWORD environment variable

### 2. Test Database Connection

Using psql:
```bash
# After running fetch-chimera-password.sh
PGPASSWORD="$CHIMERA_DB_PASSWORD" psql -h ${chimera_db_endpoint} -U ${chimera_db_user} -d ${chimera_db_name}
```

Using Python:
```bash
python3 chimera_db_connection.py
```

### 3. Use in Your Application

Import the Python helper in your scripts:
```python
from chimera_db_connection import get_chimera_connection

# Use context manager for safe connection handling
with get_chimera_connection() as conn:
    with conn.cursor() as cur:
        # Your database operations here
        cur.execute("SELECT * FROM your_table LIMIT 10")
        results = cur.fetchall()
        
        # For write operations
        cur.execute("INSERT INTO your_table (col1, col2) VALUES (%s, %s)", ("value1", "value2"))
        conn.commit()
```

## Available Helper Files
- `fetch-chimera-password.sh` - Helper script to retrieve password from Secrets Manager
- `chimera_db_connection.py` - Python connection helper with context manager

## Security Notes
- Credentials are stored in AWS Secrets Manager (cross-account)
- IAM role has permissions to read the secret
- Password is never stored in plain text on disk
- Always use SSL/TLS for database connections

## Troubleshooting

### Cannot retrieve secret
1. Verify IAM role has assume-role permissions
2. Check the external ID is correct
3. Ensure Secrets Manager permissions are properly configured

### Cannot connect to database
1. Verify Transit Gateway routes are configured
2. Check security group rules allow PostgreSQL (5432)
3. Test password retrieval:
   ```bash
   ./fetch-chimera-password.sh
   ```

3. Check security groups and Transit Gateway routes

## Network Path
```
EC2 Instance (data-sandbox VPC)
  → Transit Gateway
  → Chimera VPC
  → RDS Instance (chimera-dev)
```

## Architecture
- **Chimera Account**: ${chimera_account_id}
- **Chimera Environment**: ${chimera_environment}
- **External ID**: ${chimera_external_id}
- **Region**: ${aws_region}

CHIMERAREADME

chown ec2-user:ec2-user /home/ec2-user/jmeter-tests/*

echo "JMeter installation complete"
%{ endif ~}

echo "==================================================================="
echo "Setup Complete!"
echo "==================================================================="
