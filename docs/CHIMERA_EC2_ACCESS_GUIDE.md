# Chimera EC2 Testing Instance - Access and Usage Guide

## Overview
This guide provides step-by-step instructions for accessing the Chimera test EC2 instance and connecting to the Chimera database.

## Prerequisites
- AWS CLI configured with your credentials
- Access to the data-sandbox AWS account (851725615284)
- SSH key pair configured (jmeter_key_name)

---

## Step 1: Get EC2 Instance Information

First, get the instance details:

```bash
# Get instance ID and private IP
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=hermes-data-sandbox-chimera-test-ec2" \
            "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].[InstanceId,PrivateIpAddress,State.Name]' \
  --output table \
  --region us-east-1 \
  --profile data-sandbox-sso-administrator-access
```

Or get complete details:
```bash
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=hermes-data-sandbox-chimera-test-ec2" \
  --region us-east-1 \
  --profile data-sandbox-sso-administrator-access \
  --output json | jq '.Reservations[0].Instances[0] | {InstanceId, PrivateIpAddress, State}'
```

---

## Step 2: Connect to the EC2 Instance

You have **two options** to connect to the instance:

### Option A: AWS Systems Manager (SSM) - RECOMMENDED
This method works without SSH keys and doesn't require direct network access:

```bash
# Get the instance ID first
INSTANCE_ID=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=hermes-data-sandbox-chimera-test-ec2" \
            "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].InstanceId' \
  --output text \
  --region us-east-1 \
  --profile data-sandbox-sso-administrator-access)

# Connect via SSM
aws ssm start-session --target $INSTANCE_ID --region us-east-1 --profile data-sandbox-sso-administrator-access
```

### Option B: SSH (if you have the key and network access)
If the instance is in a public subnet or you have VPN/bastion access:

```bash
# Get the private IP
PRIVATE_IP=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=hermes-data-sandbox-chimera-test-ec2" \
            "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' \
  --output text \
  --region us-east-1 \
  --profile data-sandbox-sso-administrator-access)

# SSH to the instance (replace with your actual key file name)
ssh -i ~/.ssh/your-jmeter-key.pem ec2-user@$PRIVATE_IP
```

---

## Step 3: Once Connected to the EC2 Instance

After you're logged into the instance via SSM, you'll be logged in as `ssm-user`. Switch to the `ec2-user` account:

```bash
sudo su - ec2-user
```

Now you'll see a welcome message and be in the `/home/ec2-user/` directory. The instance is pre-configured with:
- PostgreSQL 15 client
- AWS CLI
- Network debugging tools
- Python 3 with boto3 and psycopg2
- Automated testing scripts

---

## Step 4: Test Chimera Database Connectivity

### Automated Testing (RECOMMENDED)
Run the comprehensive automated test script:

```bash
./test-chimera-connection.sh
```

This script will automatically test:
1. ✓ DNS resolution to Chimera database
2. ✓ Network reachability
3. ✓ PostgreSQL port 5432 connectivity
4. ✓ IAM identity verification
5. ✓ Cross-account role assumption
6. ✓ Assumed role verification
7. ✓ RDS IAM auth token generation
8. ✓ PostgreSQL database connection and query

If all tests pass, you're ready to query the database!

---

## Step 5: Manual Database Connection

If you want to connect manually or the automated script passed:

### Step 5a: Assume the Cross-Account Role

```bash
# Set your configuration (these are available in the script)
CHIMERA_ACCOUNT_ID="533267194638"
CHIMERA_ENVIRONMENT="dev"
CHIMERA_DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
CHIMERA_DB_NAME="shared_chimera_db"
CHIMERA_DB_USER="your_db_user"
CHIMERA_EXTERNAL_ID="your_external_id"
CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-your_user"

# Assume the role
ASSUMED_ROLE=$(aws sts assume-role \
  --role-arn $CROSS_ACCOUNT_ROLE_ARN \
  --role-session-name chimera-test-session \
  --external-id $CHIMERA_EXTERNAL_ID \
  --region us-east-1)

# Extract and export credentials
export AWS_ACCESS_KEY_ID=$(echo $ASSUMED_ROLE | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $ASSUMED_ROLE | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $ASSUMED_ROLE | jq -r '.Credentials.SessionToken')

# Verify you've assumed the role
aws sts get-caller-identity
```

### Step 5b: Generate RDS IAM Auth Token

```bash
# Generate the authentication token
AUTH_TOKEN=$(aws rds generate-db-auth-token \
  --hostname $CHIMERA_DB_ENDPOINT \
  --port 5432 \
  --username $CHIMERA_DB_USER \
  --region us-east-1)

echo "Auth token generated (valid for 15 minutes)"
```

### Step 5c: Connect to PostgreSQL

```bash
# Set the password environment variable
export PGPASSWORD="$AUTH_TOKEN"

# Connect to the database
psql "host=$CHIMERA_DB_ENDPOINT port=5432 dbname=$CHIMERA_DB_NAME user=$CHIMERA_DB_USER sslmode=require"
```

You should now be in a PostgreSQL interactive session!

---

## Step 6: Query the Database

Once connected, you can run SQL queries:

```sql
-- Check your connection
SELECT current_database(), current_user, version();

-- List available tables
\dt

-- Example: Count messages
SELECT COUNT(*) FROM example_messages;

-- Exit psql
\q
```

### Running Queries Without Interactive Session

```bash
# Run a single query
PGPASSWORD="$AUTH_TOKEN" psql \
  "host=$CHIMERA_DB_ENDPOINT port=5432 dbname=$CHIMERA_DB_NAME user=$CHIMERA_DB_USER sslmode=require" \
  -c "SELECT COUNT(*) FROM example_messages;"
```

---

## Common Issues and Troubleshooting

### Issue 1: Cannot Connect via SSM
**Solution:** Ensure the EC2 instance has the SSM agent running and the IAM role has `AmazonSSMManagedInstanceCore` policy attached.

```bash
# Check if instance is SSM-managed
aws ssm describe-instance-information \
  --filters "Key=InstanceIds,Values=$INSTANCE_ID" \
  --region us-east-1 \
  --profile data-sandbox-sso-administrator-access
```

### Issue 2: DNS Resolution Fails
**Solution:** Check Transit Gateway routes and VPC peering configuration.

```bash
# Test DNS from the EC2 instance
nslookup $CHIMERA_DB_ENDPOINT

# Check routes
ip route
```

### Issue 3: Port 5432 Not Accessible
**Solution:** Verify security groups and network ACLs.

```bash
# Test port connectivity
nc -zv $CHIMERA_DB_ENDPOINT 5432

```bash
# Check security group rules
aws ec2 describe-security-groups \
  --group-ids sg-02931fbac4fd421d3 \
  --region us-east-1 \
  --profile data-sandbox-sso-administrator-access
```
```

### Issue 4: Role Assumption Fails
**Solution:** Verify:
- Trust relationship is configured in Chimera account
- External ID matches
- IAM role has necessary permissions

```bash
# Check current identity
aws sts get-caller-identity

# Try assuming role with debug
aws sts assume-role \
  --role-arn $CROSS_ACCOUNT_ROLE_ARN \
  --role-session-name test \
  --external-id $CHIMERA_EXTERNAL_ID \
  --debug
```

### Issue 5: Auth Token Generated but Connection Fails
**Solution:** Verify:
- RDS instance has IAM authentication enabled
- Database user exists and has `rds_iam` role
- SSL/TLS is properly configured

```bash
# Check if user has rds_iam role (from psql with regular password)
SELECT usename, useconfig FROM pg_user WHERE usename = 'your_db_user';
```

---

## Network Architecture

```
Your Machine
     │
     ├─→ AWS SSM Session Manager (RECOMMENDED)
     │        │
     │        ↓
     │   EC2 Instance (10.0.x.x)
     │        │
     │        ↓
     │   Transit Gateway
     │        │
     │        ↓
     │   Chimera VPC (10.23.0.0/16)
     │        │
     │        ↓
     │   RDS PostgreSQL (port 5432)
     │
     └─→ SSH (Alternative, if configured)
              │
              ↓
         EC2 Instance (10.0.x.x)
```

---

## Quick Reference

### Instance Details
- **Instance Name:** hermes-data-sandbox-chimera-test-ec2
- **Region:** us-east-1
- **Account:** 851725615284 (data-sandbox)
- **Security Group:** sg-02931fbac4fd421d3
- **VPC:** vpc-09df9f70e5f2f50f0

### Database Details
- **Endpoint:** shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com
- **Port:** 5432
- **Database:** shared_chimera_db
- **Authentication:** IAM (token-based)
- **Chimera Account:** 533267194638

### Useful Files on EC2 Instance
- `~/test-chimera-connection.sh` - Automated test script
- `~/CHIMERA_TESTING_GUIDE.md` - Quick reference guide
- `/var/log/user-data.log` - Instance setup logs

### Useful Commands

```bash
# Get instance ID
aws ec2 describe-instances --filters "Name=tag:Name,Values=hermes-data-sandbox-chimera-test-ec2" --query 'Reservations[0].Instances[0].InstanceId' --output text --region us-east-1 --profile data-sandbox-sso-administrator-access

# Connect via SSM
aws ssm start-session --target <instance-id> --region us-east-1 --profile data-sandbox-sso-administrator-access

# View CloudWatch logs
aws logs tail /aws/ec2/chimera-test --follow --region us-east-1 --profile data-sandbox-sso-administrator-access
```

---

## Additional Resources

- **Terraform Code:** `terraform/modules/compute/chimera-test-ec2/`
- **Infrastructure Docs:** `docs/chimera-terraform-infrastructure.md`
- **Database Schema:** `docs/CHIMERA_DATABASE_SCHEMA.md`
- **Transit Gateway Setup:** `docs/transit-gateway-chimera-access.md`

---

## Summary Workflow

1. **Get instance ID** → `aws ec2 describe-instances`
2. **Connect via SSM** → `aws ssm start-session --target <id>`
3. **Run test script** → `./test-chimera-connection.sh`
4. **If tests pass** → Database is accessible!
5. **Query database** → Use `psql` with the auth token

**Note:** Auth tokens expire after 15 minutes. You'll need to regenerate them for each new session.

---

*Last Updated: October 22, 2025*
