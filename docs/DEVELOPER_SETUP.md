# Hermes Developer Setup Guide

Welcome to Hermes! This guide will help you set up your local development environment for working on the Hermes data engineering project.

## Overview

Hermes is a data engineering project that uses CDC (Change Data Capture) and other methods to carry data from various dev, staging, and prod systems to respective Databricks workspaces. This is a non-DMS based solution that manages infrastructure using OpenTofu (Terraform).

## Prerequisites

Before you begin, ensure you have the following installed:

- [Homebrew](https://brew.sh/) (macOS package manager)
- Git
- Python 3.x
- Go 1.21+ (for Lambda development)
- Access to CTL AWS accounts via AWS SSO

## AWS Accounts Reference

| Profile | Account ID | Purpose |
|---------|------------|---------|
| `ca-primary` | 347084598518 | Canada production infrastructure |
| `ca-staging` | - | Canada staging environment |
| `ca-orchestration` | - | Canada orchestration |
| `us-primary` | - | US production infrastructure |
| `us-staging` | - | US staging environment |
| `data-sandbox` | - | Development and testing |
| `ctl-databricks` | - | Databricks workspace management |
| `shared-infra` | - | Shared infrastructure resources |
| `organization-head` | - | Organization-level access |

### Getting AWS SSO Access

1. **Request access** via IT ticket or ask your manager
2. **Required roles** for Hermes development:
   - `sso-administrator-access` or `sso-databricks-workspace-admin` for infrastructure work
   - `sso-developer` for read-only access
3. **Access portal**: https://crisistextline.awsapps.com/start
4. **Typical turnaround**: 1-2 business days

## Initial Setup

### 1. Clone the Repository

```bash
git clone git@github.com:CrisisTextLine/hermes.git
cd hermes
```

### 2. Install Core Tools

Install the required command-line tools:

```bash
# AWS CLI
brew install awscli

# OpenTofu (Terraform alternative)
brew install opentofu

# Terraform Docs (for documentation generation)
brew install terraform-docs

# Pre-commit (for git hooks)
brew install pre-commit

# Go (for Lambda development)
brew install go
```

### 3. Install AWS SSO CLI (Recommended)

The `aws-sso-cli` tool simplifies multi-account authentication:

```bash
# Install aws-sso-cli
brew install synfinatic/aws-sso-cli/aws-sso-cli

# Initial setup (one-time) - follow the prompts
aws-sso config

# Login to all accounts at once
aws-sso login

# Execute commands with specific account credentials
aws-sso exec -p <profile-name> -- <command>
```

**Note:** This is different from the built-in `aws sso login` command:
| Command | Tool | Description |
|---------|------|-------------|
| `aws sso login` | AWS CLI (built-in) | Authenticates one profile at a time |
| `aws-sso login` | aws-sso-cli (third-party) | Caches credentials for all accounts at once |

For cross-account work (most Hermes tasks), `aws-sso-cli` is recommended.

### 4. Configure AWS CLI

1. Edit your AWS config file (create it if it doesn't exist):
   ```bash
   code ~/.aws/config
   ```

2. Replace all contents with the configuration template from [`docs/config/aws_config`](config/aws_config)

3. Replace all occurrences of `<put your name here>` with your name (for CloudTrail logging purposes)

4. To authenticate into AWS:
   - Find the role you need in AWS Access Portal (e.g., `sso-databricks-workspace-admin`)
   - Look up the corresponding profile name in your `~/.aws/config` file
   - Set your AWS profile:
     ```bash
     export AWS_PROFILE=ctl-databricks-workspace-admin
     ```
   - Login via SSO:
     ```bash
     aws sso login
     # Or using aws-sso-cli for all accounts:
     aws-sso login
     ```
   - Verify access:
     ```bash
     aws s3 ls
     ```

See [setup-awscli-terraform.md](setup-awscli-terraform.md) for detailed AWS CLI setup instructions.

### 5. Install Pre-commit Hooks

Pre-commit hooks ensure code quality and consistency before commits:

```bash
# Install hooks
pre-commit install

# Test the installation (optional)
pre-commit run --all-files
```

The pre-commit hooks will automatically:
- Check TOML and YAML file syntax
- Detect private keys
- Fix end-of-file issues
- Validate test naming conventions
- Format Terraform/OpenTofu files recursively in the `terraform/` directory
- Prevent commits to protected branches

**Note:** Pre-commit hooks run on your local machine before commits. Make sure to install them to maintain code quality standards.

### 6. Environment Variables

For most Databricks-related infrastructure work, set these environment variables:

```bash
export AWS_PROFILE=ctl-databricks-workspace-admin
export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=ctl-databricks-workspace-admin
```

For other services (e.g., conversation simulation lambdas), use:

```bash
export AWS_PROFILE=ctl-databricks-dev-rw
export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=ctl-databricks-dev-rw
```

**Tip:** Add these to your shell profile (`~/.bashrc`, `~/.zshrc`, or `~/.profile`) to persist across sessions.

## Repository Structure

```
hermes/
├── docs/                      # Documentation (you are here)
│   ├── DEVELOPER_SETUP.md     # This file
│   ├── TESTING_GUIDE.md       # Testing documentation
│   └── config/                # Configuration templates
├── lambdas/                   # Lambda function source code
│   ├── khp-webchat-export/    # KHP data export Lambda (Go)
│   └── .../                   # Other Lambda functions
├── scripts/                   # Utility scripts
│   └── test-ecr-permissions.sh
├── terraform/
│   ├── accounts/
│   │   ├── ca-primary/        # Canada account infrastructure
│   │   ├── data-sandbox/      # Development/sandbox infrastructure
│   │   └── ctl-databricks/    # Databricks workspace infrastructure
│   │       ├── ctl-dev/
│   │       ├── ctl-external-contractors/
│   │       └── shared-infrastructure/
│   ├── bootstrap/             # S3 backend and deployment roles
│   ├── modules/               # Reusable Terraform modules
│   │   ├── databricks/        # Databricks-specific modules
│   │   ├── iam/               # Cross-account IAM roles
│   │   ├── database/          # Database connection management
│   │   └── ...                # Other modules
│   └── spacelift/             # Spacelift stack configurations
│       ├── data-sandbox/
│       └── ctl-databricks/
└── .github/                   # GitHub Actions workflows
```

## Development Workflow

### Working with Terraform/OpenTofu

#### Testing Your Changes

1. Navigate to the module you want to work on:
   ```bash
   cd terraform/accounts/data-sandbox
   ```

2. Initialize Terraform:
   ```bash
   tofu init
   ```

3. Plan your changes:
   ```bash
   tofu plan
   ```

4. Apply changes (when ready):
   ```bash
   tofu apply
   ```

**Note:** For cross-account access, you may need to use `aws-sso` to execute commands with the correct credentials:
```bash
# First, authenticate to all accounts
aws-sso login

# Then run tofu with the appropriate profile
aws-sso exec -p ca-primary -- tofu plan
```

#### Formatting Code

Always format your Terraform files before committing:

```bash
# Format recursively
tofu fmt -recursive

# Or let pre-commit handle it automatically on commit
```

The pre-commit hook will automatically format Terraform files in the `terraform/` directory when you commit.

### Working with Lambdas

Lambda functions in Hermes are written in Go and deployed via Terraform.

#### Lambda Directory Structure

Each Lambda has its own directory under `lambdas/`:

```
lambdas/khp-webchat-export/
├── main.go                    # Entry point
├── go.mod                     # Go module definition
├── go.sum                     # Dependency checksums
└── internal/                  # Internal packages
    ├── config/                # Configuration loading
    ├── database/              # Database connections
    ├── export/                # Export logic (CSV, S3)
    └── secrets/               # Secrets Manager integration
```

#### Local Lambda Development

1. Navigate to the Lambda directory:
   ```bash
   cd lambdas/khp-webchat-export
   ```

2. Install dependencies:
   ```bash
   go mod download
   ```

3. Run tests:
   ```bash
   go test ./...
   ```

4. Build locally (for testing):
   ```bash
   GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
   ```

#### Lambda Deployment

Lambda deployments are managed through Terraform in `terraform/accounts/<account>/`. Changes are applied via Spacelift when PRs are merged.

### Git Workflow

1. Create a feature branch:
   ```bash
   git checkout -b DATA-XXXX/your-feature-description
   ```

2. Make your changes

3. Pre-commit hooks will run automatically when you commit:
   ```bash
   git add .
   git commit -m "DATA-XXXX: Your commit message"
   ```

4. Push your changes:
   ```bash
   git push origin DATA-XXXX/your-feature-description
   ```

5. Create a Pull Request on GitHub

See [branching-strategy.md](branching-strategy.md) for detailed Git workflow information.

## Spacelift (CI/CD for Infrastructure)

Spacelift is our infrastructure CI/CD platform. It automatically plans and applies Terraform changes when PRs are merged.

### How Spacelift Works

1. **PR Created** - Spacelift runs `tofu plan` and comments the plan on the PR
2. **PR Merged** - Spacelift runs `tofu apply` automatically
3. **Manual Runs** - Can be triggered from the Spacelift UI for debugging

### Spacelift Stacks

Stacks are defined in `terraform/spacelift/`:

| Stack | Purpose |
|-------|---------|
| `data-sandbox` | Development infrastructure |
| `ctl-databricks` | Databricks workspaces |

### Accessing Spacelift

1. Go to: https://crisistextline.app.spacelift.io
2. Login with your CTL credentials
3. Navigate to the relevant stack to see runs and logs

### When to Use Spacelift vs Local

| Scenario | Use |
|----------|-----|
| Testing changes before PR | Local `tofu plan` |
| Applying production changes | Spacelift (via merged PR) |
| Debugging failed applies | Spacelift UI logs |
| Emergency fixes | Local with caution + Spacelift sync |

## Testing

### Infrastructure Testing

See [TESTING_GUIDE.md](TESTING_GUIDE.md) for comprehensive testing information.

### ECR Permissions Testing

Test ECR permissions for container registry access:

```bash
./scripts/test-ecr-permissions.sh
```

### Lambda Testing

```bash
cd lambdas/<lambda-name>
go test ./...

# With coverage
go test -cover ./...

# Verbose output
go test -v ./...
```

## Troubleshooting

### Common Issues

#### Provider/Cache Issues

If you encounter provider or cache-related errors:

```bash
# Clear cache and trigger fresh provider startup
rm -rf .terragrunt-cache .terraform .terraform.lock.hcl

# Give provider handshake more time
export TF_PLUGIN_CLIENT_TIMEOUT=3m
```

#### Verbose Logging

For debugging Terraform issues:

```bash
TF_LOG=DEBUG tofu plan
```

#### Clean All Caches

If you need a complete fresh start:

```bash
find . -name "*.tfstate*" -delete && \
find . -name ".terraform.lock.hcl" -delete && \
find . -name ".terraform" -type d -exec rm -rf {} + 2>/dev/null || true
```

#### Pre-commit Installation Issues

If pre-commit isn't found after installation:

```bash
# Ensure Homebrew bin is in PATH
export PATH="/usr/local/bin:$PATH"

# Reinstall pre-commit
brew reinstall pre-commit

# Reinstall hooks
pre-commit install
```

### AWS SSO Session Expiry

If you get authentication errors, your SSO session may have expired:

```bash
# Using built-in AWS CLI
aws sso login

# Using aws-sso-cli (refreshes all accounts)
aws-sso login
```

Sessions typically last 8 hours and need to be refreshed.

## Additional Resources

### Documentation

- [Cross-Account Database Access](cross-account-access.md) - Secure access from data-sandbox to Chimera PostgreSQL
- [AWS CLI & Terraform Setup](setup-awscli-terraform.md) - Detailed infrastructure tooling setup
- [Chimera Infrastructure](chimera-terraform-infrastructure.md) - Chimera-specific Terraform documentation
- [Branching Strategy](branching-strategy.md) - Git workflow and branching conventions
- [Testing Guide](TESTING_GUIDE.md) - Comprehensive testing documentation

### Key Features

- **Cross-Account Database Access**: IAM-based PostgreSQL authentication with 15-minute tokens
- **Infrastructure as Code**: OpenTofu (Terraform) for multi-environment management
- **CDC Pipelines**: Change Data Capture from various sources to Databricks
- **Lambda Functions**: Go-based serverless functions for data processing

## Getting Help

- Check existing documentation in the `docs/` directory
- Review the main [README.md](../README.md)
- Ask your team for assistance with specific CTL infrastructure questions
- For AWS SSO access issues, contact the DevOps team

## Quick Reference

```bash
# AWS Login (choose one method)
aws sso login                              # Single profile (built-in)
aws-sso login                              # All profiles (recommended)

# Cross-account command execution
aws-sso exec -p ca-primary -- aws s3 ls

# Terraform/OpenTofu workflow
cd terraform/accounts/data-sandbox
tofu init
tofu plan
tofu apply

# Format Terraform files
tofu fmt -recursive

# Lambda development
cd lambdas/khp-webchat-export
go mod download
go test ./...
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go

# Pre-commit hooks
pre-commit install
pre-commit run --all-files
```

Welcome to the team!
