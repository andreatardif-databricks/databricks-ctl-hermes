# hermes
A Data engineering project which uses CDC & other methods that carry data over from various dev, staging & prod systems to respective Databricks workspaces. A non-DMS based solution.

## Development Setup

### Python Development
For Python development (convosim lambdas), install development dependencies:
```bash
# Using uv (recommended - fast package manager)
pip install uv
uv sync

# Or using pip
pip install -r requirements-dev.txt

# Install pre-commit hooks
pre-commit install
```

This sets up automatic formatting and linting checks using:
- **Ruff**: Fast all-in-one Python linter and formatter (replaces black, isort, flake8)

To format all files initially:
```bash
# Using uv
uv run ruff check --fix .
uv run ruff format .

# Or using pre-commit
pre-commit run --all-files
```

All checks run automatically on commit and in CI/CD on pull requests.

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
