# hermes
A Data engineering project which uses CDC & other methods that carry data over from various dev, staging & prod systems to respective Databricks workspaces. A non-DMS based solution.

## Features

### Cross-Account Database Access
Secure cross-account access from data-sandbox (851725615284) to Chimera PostgreSQL database using IAM authentication.

**Quick Test:**
```bash
# Prerequisites: brew install postgresql jq
./scripts/test_chimera_connection.sh
```

**Key Components:**
- ✅ IAM cross-account roles with external ID validation
- ✅ PostgreSQL IAM authentication (no passwords)
- ✅ Automated connection scripts and Python classes
- ✅ 15-minute token-based authentication

See [Cross-Account Access Documentation](./docs/cross-account-access.md) for full details.

## Infrastructure

### Terraform/OpenTofu Structure
```
terraform/
├── accounts/data-sandbox/     # Main data-sandbox infrastructure
├── modules/iam/              # Cross-account IAM roles
├── modules/database/         # Database connection management
└── bootstrap/               # S3 backend and deployment roles
```

### Deployment
```bash
cd terraform/accounts/data-sandbox
tofu init && tofu apply
```
