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
# PASSWORD AUTH SCRIPTS (conditional)
# ==============================================================================
%{ if enable_password_auth ~}
echo "Creating password auth helper scripts..."

# Script to get credentials from Secrets Manager
cat > /home/ec2-user/get-password-credentials.sh << 'PWSCRIPT_EOF'
#!/bin/bash
# Get database credentials from Secrets Manager (password auth)
set -e

SECRET_NAME="${password_auth_secret_name}"
AWS_REGION="${aws_region}"

echo "Retrieving credentials from: $SECRET_NAME"

SECRET_VALUE=$(aws secretsmanager get-secret-value \
    --secret-id "$SECRET_NAME" \
    --region "$AWS_REGION" \
    --query 'SecretString' \
    --output text 2>&1)

if [ $? -eq 0 ]; then
    DB_USER=$(echo "$SECRET_VALUE" | jq -r '.username')
    DB_HOST=$(echo "$SECRET_VALUE" | jq -r '.host')
    DB_PORT=$(echo "$SECRET_VALUE" | jq -r '.port')
    DB_NAME=$(echo "$SECRET_VALUE" | jq -r '.dbname')

    echo "Database: $DB_NAME"
    echo "Host: $DB_HOST"
    echo "Port: $DB_PORT"
    echo "User: $DB_USER"

    if [ "$1" == "--export" ]; then
        PASSWORD=$(echo "$SECRET_VALUE" | jq -r '.password')
        echo "export PGHOST='$DB_HOST'"
        echo "export PGPORT='$DB_PORT'"
        echo "export PGDATABASE='$DB_NAME'"
        echo "export PGUSER='$DB_USER'"
        echo "export PGPASSWORD='$PASSWORD'"
    fi
else
    echo "Failed to retrieve credentials: $SECRET_VALUE"
    exit 1
fi
PWSCRIPT_EOF

chmod +x /home/ec2-user/get-password-credentials.sh
chown ec2-user:ec2-user /home/ec2-user/get-password-credentials.sh

# Script to test password auth connection
cat > /home/ec2-user/test-password-connection.sh << 'PWTESTSCRIPT_EOF'
#!/bin/bash
# Test database connection using password authentication
set -e

SECRET_NAME="${password_auth_secret_name}"
AWS_REGION="${aws_region}"
DB_ENDPOINT="${chimera_db_endpoint}"

echo "==================================================================="
echo "Testing Password Auth Database Connection"
echo "==================================================================="

# Get credentials
echo "Fetching credentials from Secrets Manager..."
SECRET_VALUE=$(aws secretsmanager get-secret-value \
    --secret-id "$SECRET_NAME" \
    --region "$AWS_REGION" \
    --query 'SecretString' \
    --output text)

DB_USER=$(echo "$SECRET_VALUE" | jq -r '.username')
DB_PASSWORD=$(echo "$SECRET_VALUE" | jq -r '.password')
DB_NAME=$(echo "$SECRET_VALUE" | jq -r '.dbname')

echo "User: $DB_USER"
echo "Database: $DB_NAME"

# Test connection
echo ""
echo "Connecting to database..."
export PGPASSWORD="$DB_PASSWORD"

RESULT=$(psql \
    "host=$DB_ENDPOINT port=5432 dbname=$DB_NAME user=$DB_USER sslmode=require" \
    -c "SELECT current_database(), current_user, version();" \
    -t 2>&1)

if [ $? -eq 0 ]; then
    echo "SUCCESS - Connected to database!"
    echo "$RESULT"
else
    echo "FAILED - $RESULT"
    exit 1
fi
PWTESTSCRIPT_EOF

chmod +x /home/ec2-user/test-password-connection.sh
chown ec2-user:ec2-user /home/ec2-user/test-password-connection.sh

echo "Password auth scripts created"
%{ endif ~}

# ==============================================================================
# CHIMERA IAM AUTH TESTING SCRIPT
# ==============================================================================
echo "Creating Chimera IAM auth connection test script..."
cat > /home/ec2-user/test-chimera-connection.sh << 'SCRIPT_EOF'
#!/bin/bash
# ==============================================================================
# CHIMERA DATABASE CONNECTION TESTING SCRIPT
# ==============================================================================
# This script tests connectivity to the Chimera database step by step

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration (injected by Terraform)
CHIMERA_ACCOUNT_ID="${chimera_account_id}"
CHIMERA_ENVIRONMENT="${chimera_environment}"
CHIMERA_DB_ENDPOINT="${chimera_db_endpoint}"
CHIMERA_DB_NAME="${chimera_db_name}"
CHIMERA_DB_USER="${chimera_db_user}"
CHIMERA_EXTERNAL_ID="${chimera_external_id}"
CROSS_ACCOUNT_ROLE_ARN="${cross_account_role_arn}"
AWS_REGION="${aws_region}"

echo "==================================================================="
echo "Chimera Database Connection Test"
echo "==================================================================="
echo ""

# Test 1: DNS Resolution
echo -e "$${YELLOW}[Test 1/8]$${NC} Testing DNS resolution..."
if nslookup $CHIMERA_DB_ENDPOINT > /dev/null 2>&1; then
    DB_IP=$(nslookup $CHIMERA_DB_ENDPOINT | grep -A1 "Name:" | tail -1 | awk '{print $2}')
    echo -e "$${GREEN}✓ PASS$${NC} - DNS resolves to: $DB_IP"
else
    echo -e "$${RED}✗ FAIL$${NC} - DNS resolution failed"
    exit 1
fi
echo ""

# Test 2: Network Reachability (ping)
echo -e "$${YELLOW}[Test 2/8]$${NC} Testing network reachability (ping)..."
if ping -c 3 -W 2 $DB_IP > /dev/null 2>&1; then
    echo -e "$${GREEN}✓ PASS$${NC} - Host is reachable"
else
    echo -e "$${YELLOW}⚠ WARNING$${NC} - Ping failed (may be blocked by ICMP rules, continuing...)"
fi
echo ""

# Test 3: Port Connectivity
echo -e "$${YELLOW}[Test 3/8]$${NC} Testing PostgreSQL port 5432 connectivity..."
if timeout 5 bash -c "cat < /dev/null > /dev/tcp/$DB_IP/5432" 2>/dev/null; then
    echo -e "$${GREEN}✓ PASS$${NC} - Port 5432 is open"
else
    echo -e "$${RED}✗ FAIL$${NC} - Cannot connect to port 5432"
    echo "This could be:"
    echo "  - Missing route to Chimera VPC (check Transit Gateway)"
    echo "  - Security group blocking traffic"
    echo "  - Network ACL blocking traffic"
    exit 1
fi
echo ""

# Test 4: Check current IAM identity
echo -e "$${YELLOW}[Test 4/8]$${NC} Checking current IAM identity..."
CURRENT_IDENTITY=$(aws sts get-caller-identity 2>&1)
if [ $? -eq 0 ]; then
    echo -e "$${GREEN}✓ PASS$${NC} - Current identity:"
    echo "$CURRENT_IDENTITY" | jq .
else
    echo -e "$${RED}✗ FAIL$${NC} - Failed to get caller identity"
    exit 1
fi
echo ""

# Test 5: Assume cross-account role
echo -e "$${YELLOW}[Test 5/8]$${NC} Assuming cross-account role..."
ASSUMED_ROLE=$(aws sts assume-role \
    --role-arn $CROSS_ACCOUNT_ROLE_ARN \
    --role-session-name chimera-test-session \
    --external-id $CHIMERA_EXTERNAL_ID \
    --region $AWS_REGION 2>&1)

if [ $? -eq 0 ]; then
    echo -e "$${GREEN}✓ PASS$${NC} - Successfully assumed role"

    # Extract credentials
    export AWS_ACCESS_KEY_ID=$(echo $ASSUMED_ROLE | jq -r '.Credentials.AccessKeyId')
    export AWS_SECRET_ACCESS_KEY=$(echo $ASSUMED_ROLE | jq -r '.Credentials.SecretAccessKey')
    export AWS_SESSION_TOKEN=$(echo $ASSUMED_ROLE | jq -r '.Credentials.SessionToken')

    echo "Assumed role ARN: $(echo $ASSUMED_ROLE | jq -r '.AssumedRoleUser.Arn')"
else
    echo -e "$${RED}✗ FAIL$${NC} - Failed to assume role"
    echo "$ASSUMED_ROLE"
    echo ""
    echo "Possible issues:"
    echo "  - Trust relationship not configured"
    echo "  - External ID mismatch"
    echo "  - IAM permissions missing"
    exit 1
fi
echo ""

# Test 6: Verify assumed identity
echo -e "$${YELLOW}[Test 6/8]$${NC} Verifying assumed identity..."
ASSUMED_IDENTITY=$(aws sts get-caller-identity 2>&1)
if [ $? -eq 0 ]; then
    echo -e "$${GREEN}✓ PASS$${NC} - Assumed identity:"
    echo "$ASSUMED_IDENTITY" | jq .
else
    echo -e "$${RED}✗ FAIL$${NC} - Failed to verify assumed identity"
    exit 1
fi
echo ""

# Test 7: Generate RDS auth token
echo -e "$${YELLOW}[Test 7/8]$${NC} Generating RDS IAM auth token..."
AUTH_TOKEN=$(aws rds generate-db-auth-token \
    --hostname $CHIMERA_DB_ENDPOINT \
    --port 5432 \
    --username $CHIMERA_DB_USER \
    --region $AWS_REGION 2>&1)

if [ $? -eq 0 ]; then
    echo -e "$${GREEN}✓ PASS$${NC} - Auth token generated (first 50 chars):"
    echo "$${AUTH_TOKEN:0:50}..."
else
    echo -e "$${RED}✗ FAIL$${NC} - Failed to generate auth token"
    echo "$AUTH_TOKEN"
    exit 1
fi
echo ""

# Test 8: Connect to PostgreSQL database
echo -e "$${YELLOW}[Test 8/8]$${NC} Connecting to PostgreSQL database..."
echo "Using connection string:"
echo "  Host: $CHIMERA_DB_ENDPOINT"
echo "  Port: 5432"
echo "  Database: $CHIMERA_DB_NAME"
echo "  User: $CHIMERA_DB_USER"
echo ""

export PGPASSWORD="$AUTH_TOKEN"

# Test connection with a simple query
QUERY_RESULT=$(psql \
    "host=$CHIMERA_DB_ENDPOINT port=5432 dbname=$CHIMERA_DB_NAME user=$CHIMERA_DB_USER sslmode=require" \
    -c "SELECT current_database(), current_user, version();" \
    -t \
    2>&1)

if [ $? -eq 0 ]; then
    echo -e "$${GREEN}✓ PASS$${NC} - Successfully connected to database!"
    echo ""
    echo "Database info:"
    echo "$QUERY_RESULT"
else
    echo -e "$${RED}✗ FAIL$${NC} - Failed to connect to database"
    echo "$QUERY_RESULT"
    echo ""
    echo "Possible issues:"
    echo "  - IAM database authentication not enabled on RDS"
    echo "  - User doesn't exist or lacks rds_iam role"
    echo "  - SSL certificate issues"
    exit 1
fi
echo ""

echo "==================================================================="
echo -e "$${GREEN}ALL TESTS PASSED!$${NC}"
echo "==================================================================="
echo ""
echo "You can now query the database. Example:"
echo ""
echo "  PGPASSWORD=\"\$AUTH_TOKEN\" psql \\"
echo "    \"host=$CHIMERA_DB_ENDPOINT port=5432 dbname=$CHIMERA_DB_NAME user=$CHIMERA_DB_USER sslmode=require\" \\"
echo "    -c \"SELECT COUNT(*) FROM example_messages;\""
echo ""
echo "Or start an interactive session:"
echo ""
echo "  PGPASSWORD=\"\$AUTH_TOKEN\" psql \\"
echo "    \"host=$CHIMERA_DB_ENDPOINT port=5432 dbname=$CHIMERA_DB_NAME user=$CHIMERA_DB_USER sslmode=require\""
echo ""
SCRIPT_EOF

# Make the script executable
chmod +x /home/ec2-user/test-chimera-connection.sh
chown ec2-user:ec2-user /home/ec2-user/test-chimera-connection.sh

# ==============================================================================
# CHIMERA TESTING GUIDE
# ==============================================================================
cat > /home/ec2-user/CHIMERA_TESTING_GUIDE.md << 'GUIDE_EOF'
# Chimera Database Testing Guide

## Quick Start

Run the automated test script:
```bash
./test-chimera-connection.sh
```

This will test all layers of connectivity and report exactly where any issues are.

%{ if enable_password_auth ~}
## Password Authentication (Recommended for JMeter)

For load testing, use the password-based authentication:
```bash
# View credentials (no password shown)
./get-password-credentials.sh

# Test connection
./test-password-connection.sh

# Export env vars for psql
eval $(./get-password-credentials.sh --export)
psql -c "SELECT version();"
```
%{ endif ~}

## Manual Testing Commands

### Network Layer
```bash
# DNS resolution
nslookup ${chimera_db_endpoint}

# Port connectivity
nc -zv ${chimera_db_endpoint} 5432

# Route check
ip route
```

### IAM Layer
```bash
# Assume cross-account role
aws sts assume-role \
  --role-arn ${cross_account_role_arn} \
  --role-session-name test \
  --external-id ${chimera_external_id}

# Set credentials (after assume-role)
export AWS_ACCESS_KEY_ID=...
export AWS_SECRET_ACCESS_KEY=...
export AWS_SESSION_TOKEN=...

# Generate auth token
aws rds generate-db-auth-token \
  --hostname ${chimera_db_endpoint} \
  --port 5432 \
  --username ${chimera_db_user} \
  --region ${aws_region}
```

### Database Layer
```bash
# Connect to database
PGPASSWORD="<auth-token>" psql \
  "host=${chimera_db_endpoint} port=5432 dbname=${chimera_db_name} user=${chimera_db_user} sslmode=require"

# Run a query
PGPASSWORD="<auth-token>" psql \
  "host=${chimera_db_endpoint} port=5432 dbname=${chimera_db_name} user=${chimera_db_user} sslmode=require" \
  -c "SELECT COUNT(*) FROM example_messages;"
```

## Configuration

- **DB Endpoint**: ${chimera_db_endpoint}
- **DB Name**: ${chimera_db_name}
- **DB User (IAM)**: ${chimera_db_user}
%{ if enable_password_auth ~}
- **DB User (Password)**: ${password_auth_db_user}
- **Secret Name**: ${password_auth_secret_name}
%{ endif ~}
- **Cross-Account Role**: ${cross_account_role_arn}
- **Region**: ${aws_region}

## Troubleshooting

If tests fail, check:
1. Transit Gateway attachment exists
2. Routes to Chimera VPC point to TGW
3. Security groups allow outbound to Chimera DB port 5432
4. Chimera security group allows inbound from data-sandbox VPC
5. IAM role trust relationship configured
6. RDS IAM authentication enabled
GUIDE_EOF

chown ec2-user:ec2-user /home/ec2-user/CHIMERA_TESTING_GUIDE.md

# ==============================================================================
# MOTD (Message of the Day)
# ==============================================================================
cat > /etc/motd << 'MOTD_EOF'

    ╔═══════════════════════════════════════════════════════════════╗
    ║                                                               ║
    ║       Chimera JMeter Load Testing EC2 Instance                ║
    ║                                                               ║
    ║  This instance is configured for:                             ║
    ║  - Chimera database connectivity testing                      ║
    ║  - JMeter load testing with PostgreSQL                        ║
    ║                                                               ║
    ╚═══════════════════════════════════════════════════════════════╝

    Quick Start:
    ------------
    Run the automated test script:
      $ ./test-chimera-connection.sh

    For password auth (JMeter):
      $ ./test-password-connection.sh

    Read the testing guide:
      $ cat CHIMERA_TESTING_GUIDE.md

    Tools installed:
      - PostgreSQL 15 client (psql)
      - JMeter 5.6.3 with PostgreSQL JDBC
      - AWS CLI
      - Network tools (telnet, nc, traceroute)
      - Python 3 with boto3 and psycopg2

MOTD_EOF

echo "==================================================================="
echo "Chimera JMeter EC2 Setup Complete!"
echo "==================================================================="
echo "Installed:"
echo "  - PostgreSQL 15 client"
echo "  - AWS CLI"
echo "  - Network debugging tools"
echo "  - Python 3 with boto3 and psycopg2"
%{ if install_jmeter ~}
echo "  - JMeter 5.6.3 with PostgreSQL JDBC driver"
%{ endif ~}
echo ""
echo "Created:"
echo "  - /home/ec2-user/test-chimera-connection.sh"
%{ if enable_password_auth ~}
echo "  - /home/ec2-user/get-password-credentials.sh"
echo "  - /home/ec2-user/test-password-connection.sh"
%{ endif ~}
echo "  - /home/ec2-user/CHIMERA_TESTING_GUIDE.md"
echo "==================================================================="
