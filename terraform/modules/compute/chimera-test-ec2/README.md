# Chimera Test EC2 Module

This Terraform module creates an EC2 instance specifically designed for testing and debugging connectivity to the Chimera database via Transit Gateway and cross-account IAM authentication.

## Purpose

This EC2 instance provides an interactive environment to:
- Test network connectivity to Chimera database through Transit Gateway
- Debug IAM cross-account role assumption
- Verify RDS IAM authentication
- Execute PostgreSQL queries interactively
- Troubleshoot connectivity issues layer by layer

## What's Included

### Installed Tools
- **PostgreSQL 15 client** (`psql`) - For database connections
- **AWS CLI** - For IAM operations and RDS auth token generation
- **Network tools** - `telnet`, `nc`, `traceroute`, `tcpdump` for debugging
- **Python 3** with `boto3` and `psycopg2-binary` for scripting

### Auto-Generated Scripts
- **/home/ec2-user/test-chimera-connection.sh** - Automated test script that checks all layers
- **/home/ec2-user/CHIMERA_TESTING_GUIDE.md** - Quick reference guide

## Usage

### Deploy the EC2 Instance

```hcl
module "chimera_test_ec2" {
  source = "../../modules/compute/chimera-test-ec2"

  project_name = "hermes"
  environment  = "data-sandbox"
  aws_region   = "us-east-1"
  common_tags  = var.common_tags

  # Network Configuration
  vpc_id    = module.estuary_vpc.vpc_id
  subnet_id = module.estuary_vpc.private_subnet_ids[0]

  # EC2 Configuration
  instance_type    = "t3.small"
  key_name         = "your-ssh-key-name"
  root_volume_size = 20

  # SSH Access
  allowed_ssh_cidr_blocks = ["your.ip.address/32"]

  # Chimera Database Configuration
  chimera_account_id      = "123456789012"
  chimera_environment     = "dev"
  chimera_db_endpoint     = "chimera.cluster-xxx.us-east-1.rds.amazonaws.com"
  chimera_db_name         = "chimera_backend"
  chimera_db_user         = "chimera_data_eng_ro"
  chimera_external_id     = "external-id-value"
  cross_account_role_arn  = "arn:aws:iam::123456789012:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
}
```

### Connect to the Instance

#### Option 1: SSH (if in public subnet or via bastion)
```bash
ssh -i ~/.ssh/your-key.pem ec2-user@<instance-private-ip>
```

#### Option 2: AWS SSM Session Manager
```bash
aws ssm start-session --target <instance-id>
```

### Run the Automated Test

Once connected:
```bash
./test-chimera-connection.sh
```

This script will test:
1. DNS resolution
2. Network reachability (ping)
3. Port 5432 connectivity
4. Current IAM identity
5. Cross-account role assumption
6. RDS auth token generation
7. Database connection
8. Simple query execution

### Manual Testing

For step-by-step debugging, see the guide on the instance:
```bash
cat CHIMERA_TESTING_GUIDE.md
```

## Troubleshooting

The automated test script will identify exactly where connectivity fails:

| Test Failure | Likely Issue | Solution |
|-------------|--------------|----------|
| DNS resolution | VPC DNS settings | Check VPC DNS enabled |
| Network reachability | No route to Chimera | Check Transit Gateway attachment and routes |
| Port connectivity | Security group blocking | Check both data-sandbox and Chimera security groups |
| Role assumption | IAM permissions | Verify trust relationship and external ID |
| Auth token generation | RDS IAM auth disabled | Enable IAM authentication on RDS |
| Database connection | User permissions | Verify user has `rds_iam` role in PostgreSQL |
| Query execution | Table permissions | Grant SELECT permissions |

## Security

- **IAM Role** - EC2 has permissions to assume cross-account role
- **Security Group** - Allows SSH from specified CIDR blocks, all outbound
- **Encrypted Storage** - Root volume is encrypted
- **IMDSv2** - Instance metadata requires session tokens
- **No Password Auth** - Database uses IAM authentication only

## Outputs

- `instance_id` - EC2 instance ID
- `instance_private_ip` - Private IP address
- `instance_public_ip` - Public IP (if in public subnet)
- `ssh_command` - Ready-to-use SSH command
- `ssm_connect_command` - Ready-to-use SSM command
- `testing_script_location` - Path to test script on instance

## Cost

- **EC2 t3.small**: ~$0.02/hour (~$15/month)
- **EBS gp3 20GB**: ~$1.60/month
- **Total**: ~$17/month

**Tip**: Stop the instance when not actively testing to save costs.

## Example Session

```bash
$ ssh -i ~/.ssh/my-key.pem ec2-user@10.0.1.50

    ╔═══════════════════════════════════════════════════════════════╗
    ║         Chimera Database Testing EC2 Instance                 ║
    ╚═══════════════════════════════════════════════════════════════╝

$ ./test-chimera-connection.sh

===================================================================
Chimera Database Connection Test
===================================================================

[Test 1/8] Testing DNS resolution...
✓ PASS - DNS resolves to: 10.23.200.27

[Test 2/8] Testing network reachability (ping)...
✓ PASS - Host is reachable

[Test 3/8] Testing PostgreSQL port 5432 connectivity...
✓ PASS - Port 5432 is open

[Test 4/8] Checking current IAM identity...
✓ PASS - Current identity: ...

[Test 5/8] Assuming cross-account role...
✓ PASS - Successfully assumed role

[Test 6/8] Verifying assumed identity...
✓ PASS - Assumed identity: ...

[Test 7/8] Generating RDS IAM auth token...
✓ PASS - Auth token generated

[Test 8/8] Connecting to PostgreSQL database...
✓ PASS - Successfully connected to database!

===================================================================
ALL TESTS PASSED!
===================================================================
```

## Requirements

- VPC with private subnets
- Transit Gateway attachment configured
- Routes to Chimera CIDR (10.23.0.0/16) via TGW
- SSH key pair created in AWS
- Cross-account IAM role configured in Chimera account
- RDS IAM authentication enabled on Chimera database
