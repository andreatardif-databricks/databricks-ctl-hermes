#!/bin/bash
# ==============================================================================
# EC2 User Data Script - JMeter Installation and Configuration
# ==============================================================================
# This script runs on first boot to set up the EC2 instance with JMeter
# and necessary dependencies for PostgreSQL load testing

set -e

# Logging
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "=========================================="
echo "Starting JMeter EC2 Setup"
echo "=========================================="
echo "Project: ${project_name}"
echo "Environment: ${environment}"
echo "Timestamp: $(date)"

# Update system packages
echo "Updating system packages..."
dnf update -y

# Install required packages
echo "Installing required packages..."
dnf install -y \
    java-11-amazon-corretto \
    wget \
    unzip \
    htop \
    postgresql15 \
    postgresql15-contrib \
    vim

# Set Java home
export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto
echo "export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto" >> /etc/profile.d/java.sh
echo 'export PATH=$JAVA_HOME/bin:$PATH' >> /etc/profile.d/java.sh

# Install JMeter
JMETER_VERSION="5.6.3"
echo "Installing Apache JMeter $${JMETER_VERSION}..."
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

# Create working directory for test scripts
mkdir -p /home/ec2-user/jmeter-tests
chown ec2-user:ec2-user /home/ec2-user/jmeter-tests

# Create database connection info file
cat > /home/ec2-user/jmeter-tests/db_connection.properties << EOF
# Database Connection Properties
jdbc.driver=org.postgresql.Driver
jdbc.url=jdbc:postgresql://${rds_endpoint}:${rds_port}/${rds_database}
jdbc.username=${rds_username}
# Note: Password should be set separately for security
# jdbc.password=YOUR_PASSWORD_HERE

# Connection Pool Settings
jdbc.pool.max_connections=50
jdbc.pool.timeout=30000
EOF

# ==============================================================================
# CHIMERA-DEV DATABASE CONNECTION CONFIGURATION (OPTIONAL)
# ==============================================================================
# Only create chimera connection files if chimera variables are provided
%{ if chimera_db_endpoint != "" && chimera_secret_name != "" ~}

echo "=========================================="
echo "Configuring Chimera-dev Database Access"
echo "=========================================="

# Install AWS CLI and jq if not already installed
echo "Installing AWS CLI and jq..."
dnf install -y aws-cli jq

# Create helper script to fetch Chimera password from Secrets Manager
cat > /home/ec2-user/jmeter-tests/fetch-chimera-password.sh << 'FETCHEOF'
#!/bin/bash
# ==============================================================================
# FETCH CHIMERA DATABASE PASSWORD FROM AWS SECRETS MANAGER
# ==============================================================================

set -e

SECRET_NAME="${chimera_secret_name}"
REGION="${aws_region}"

echo "Fetching Chimera database credentials from Secrets Manager..."
echo "Secret: $SECRET_NAME"
echo "Region: $REGION"

# Fetch secret value
SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id "$SECRET_NAME" \
  --region "$REGION" \
  --query SecretString \
  --output text)

# Parse password from JSON
PASSWORD=$(echo "$SECRET_JSON" | jq -r '.password')

if [ -z "$PASSWORD" ] || [ "$PASSWORD" == "null" ]; then
  echo "ERROR: Failed to retrieve password from secret"
  exit 1
fi

echo "✓ Password retrieved successfully"
echo ""
echo "To use this password:"
echo "  1. Set as environment variable: export CHIMERA_DB_PASSWORD='$PASSWORD'"
echo "  2. Or use directly in connection strings"
echo ""
echo "Connection details:"
echo "  Host: ${chimera_db_endpoint}"
echo "  Port: 5432"
echo "  Database: ${chimera_db_name}"
echo "  Username: ${chimera_db_user}"
echo ""
echo "Test connection with psql:"
echo "  PGPASSWORD='$PASSWORD' psql -h ${chimera_db_endpoint} -U ${chimera_db_user} -d ${chimera_db_name}"

# Export for current session
export CHIMERA_DB_PASSWORD="$PASSWORD"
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

SECRET_NAME = "${chimera_secret_name}"
REGION = "${aws_region}"
DB_ENDPOINT = "${chimera_db_endpoint}"
DB_NAME = "${chimera_db_name}"
DB_USER = "${chimera_db_user}"

def get_db_credentials():
    """Fetch database credentials from AWS Secrets Manager"""
    client = boto3.client('secretsmanager', region_name=REGION)
    
    try:
        response = client.get_secret_value(SecretId=SECRET_NAME)
        secret = json.loads(response['SecretString'])
        return secret
    except Exception as e:
        print(f"Error fetching secret: {e}")
        raise

@contextmanager
def get_chimera_connection():
    """Context manager for Chimera database connection"""
    credentials = get_db_credentials()
    
    conn = psycopg2.connect(
        host=DB_ENDPOINT,
        port=5432,
        database=DB_NAME,
        user=DB_USER,
        password=credentials['password'],
        sslmode='require'
    )
    
    try:
        yield conn
    finally:
        conn.close()

if __name__ == "__main__":
    print("Testing Chimera database connection...")
    
    try:
        with get_chimera_connection() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                result = cur.fetchone()
                print(f"✓ Connected successfully!")
                print(f"PostgreSQL version: {result[0]}")
    except Exception as e:
        print(f"✗ Connection failed: {e}")
        exit(1)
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
- **Credentials**: Stored in AWS Secrets Manager

## Quick Start

### 1. Fetch Database Password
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

## Files Created
- `fetch-chimera-password.sh` - Helper script to retrieve password from Secrets Manager
- `chimera_db_connection.py` - Python connection helper with context manager

## Security Notes
- Credentials are stored in AWS Secrets Manager (cross-account)
- IAM role has permissions to read the secret
- Password is never stored in plain text on disk
- Always use SSL/TLS for database connections

## Troubleshooting

### Cannot retrieve secret
Verify IAM permissions:
```bash
aws secretsmanager describe-secret --secret-id ${chimera_secret_name} --region ${aws_region}
```

### Cannot connect to database
1. Check network connectivity:
   ```bash
   nc -zv ${chimera_db_endpoint} 5432
   ```

2. Verify credentials:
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
CHIMERAREADME

echo "✓ Chimera-dev database access configured"
%{ endif ~}

# Create sample JMeter test plan
cat > /home/ec2-user/jmeter-tests/sample_db_test.jmx << 'JMXEOF'
<?xml version="1.0" encoding="UTF-8"?>
<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3">
  <hashTree>
    <TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="PostgreSQL Load Test" enabled="true">
      <stringProp name="TestPlan.comments">Sample PostgreSQL load test</stringProp>
      <boolProp name="TestPlan.functional_mode">false</boolProp>
      <boolProp name="TestPlan.serialize_threadgroups">false</boolProp>
      <elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" testname="User Defined Variables" enabled="true">
        <collectionProp name="Arguments.arguments"/>
      </elementProp>
      <stringProp name="TestPlan.user_define_classpath"></stringProp>
    </TestPlan>
    <hashTree>
      <ThreadGroup guiclass="ThreadGroupGui" testclass="ThreadGroup" testname="Database Users" enabled="true">
        <stringProp name="ThreadGroup.on_sample_error">continue</stringProp>
        <elementProp name="ThreadGroup.main_controller" elementType="LoopController" guiclass="LoopControlPanel" testclass="LoopController" testname="Loop Controller" enabled="true">
          <boolProp name="LoopController.continue_forever">false</boolProp>
          <stringProp name="LoopController.loops">10</stringProp>
        </elementProp>
        <stringProp name="ThreadGroup.num_threads">5</stringProp>
        <stringProp name="ThreadGroup.ramp_time">10</stringProp>
        <longProp name="ThreadGroup.start_time">1</longProp>
        <longProp name="ThreadGroup.end_time">1</longProp>
        <boolProp name="ThreadGroup.scheduler">false</boolProp>
        <stringProp name="ThreadGroup.duration"></stringProp>
        <stringProp name="ThreadGroup.delay"></stringProp>
      </ThreadGroup>
      <hashTree>
        <JDBCSampler guiclass="TestBeanGUI" testclass="JDBCSampler" testname="Simple Query" enabled="true">
          <stringProp name="dataSource">postgres</stringProp>
          <stringProp name="query">SELECT version();</stringProp>
          <stringProp name="queryType">Select Statement</stringProp>
          <stringProp name="queryTimeout"></stringProp>
          <stringProp name="resultSetHandler">Store as String</stringProp>
          <stringProp name="resultVariable"></stringProp>
          <stringProp name="variableNames"></stringProp>
        </JDBCSampler>
        <hashTree/>
      </hashTree>
    </hashTree>
  </hashTree>
</jmeterTestPlan>
JMXEOF

# Create README with instructions
cat > /home/ec2-user/jmeter-tests/README.md << 'READMEEOF'
# JMeter Load Testing Setup

## Quick Start

### 1. Set Database Password
Edit the connection properties file:
```bash
vi ~/jmeter-tests/db_connection.properties
```

### 2. Test Database Connection
```bash
psql -h ${rds_endpoint} -p ${rds_port} -U ${rds_username} -d ${rds_database}
```

### 3. Run JMeter GUI Mode (for test development)
```bash
jmeter
```

### 4. Run JMeter in CLI Mode (for load testing)
```bash
jmeter -n -t ~/jmeter-tests/sample_db_test.jmx -l results.jtl
```

### 5. Run JMeter with Custom Properties
```bash
jmeter -n -t ~/jmeter-tests/sample_db_test.jmx \
  -l results.jtl \
  -j jmeter.log \
  -e -o report/
```

## JMeter Locations
- Installation: /opt/jmeter
- Binary: /usr/local/bin/jmeter
- JDBC Driver: /opt/jmeter/lib/postgresql-42.7.4.jar
- Test Scripts: ~/jmeter-tests/

## Database Connection Info
- Host: ${rds_endpoint}
- Port: ${rds_port}
- Database: ${rds_database}
- Username: ${rds_username}

%{ if chimera_db_endpoint != "" && chimera_secret_name != "" ~}

## Chimera-dev Database Access
- Host: ${chimera_db_endpoint}
- Port: 5432
- Database: ${chimera_db_name}
- Username: ${chimera_db_user}
- **See: CHIMERA_README.md for detailed access instructions**

### Quick Chimera Access
```bash
# Fetch credentials
./fetch-chimera-password.sh

# Test with Python
python3 chimera_db_connection.py

# Test with psql
PGPASSWORD="$CHIMERA_DB_PASSWORD" psql -h ${chimera_db_endpoint} -U ${chimera_db_user} -d ${chimera_db_name}
```
%{ endif ~}

## Useful Commands

### Check JMeter version
```bash
jmeter --version
```

### Test JDBC connection
```bash
java -cp /opt/jmeter/lib/postgresql-42.7.4.jar:/opt/jmeter/lib/ext/* \
  org.postgresql.Driver \
  jdbc:postgresql://${rds_endpoint}:${rds_port}/${rds_database} \
  ${rds_username} YOUR_PASSWORD
```

### Monitor system resources
```bash
htop
```

### View CloudWatch logs
```bash
tail -f /var/log/user-data.log
```
READMEEOF

# Set ownership for all created files
chown -R ec2-user:ec2-user /home/ec2-user/jmeter-tests

# Create completion marker
echo "JMeter installation completed successfully on $(date)" > /opt/jmeter/.install_complete

echo "=========================================="
echo "JMeter EC2 Setup Complete"
echo "=========================================="
echo "JMeter version: $${JMETER_VERSION}"
echo "PostgreSQL JDBC driver installed"
echo "Test scripts location: /home/ec2-user/jmeter-tests"
echo "View README: cat /home/ec2-user/jmeter-tests/README.md"
