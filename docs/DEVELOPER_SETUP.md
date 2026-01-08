# Hermes Developer Setup Guide

Welcome to Hermes! This guide will help you set up your local development environment for working on the Hermes data engineering project.

## Overview

Hermes is a data engineering project that uses CDC (Change Data Capture) and other methods to carry data from various dev, staging, and prod systems to respective Databricks workspaces. This is a non-DMS based solution that manages infrastructure using OpenTofu (Terraform) and Terragrunt.

## Prerequisites

Before you begin, ensure you have the following installed:

- [Homebrew](https://brew.sh/) (macOS package manager)
- Git
- Python 3.x
- Access to CTL AWS accounts via AWS SSO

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

# Terragrunt (Terraform wrapper)
brew install terragrunt

# Terraform Docs (for documentation generation)
brew install terraform-docs

# Pre-commit (for git hooks)
brew install pre-commit
```

### 3. Configure AWS CLI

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
     ```
   - Verify access:
     ```bash
     aws s3 ls
     ```

See [setup-awscli-terraform.md](setup-awscli-terraform.md) for detailed AWS CLI setup instructions.

### 4. Install Pre-commit Hooks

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

### 5. Environment Variables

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

## Development Workflow

### Working with Terraform/OpenTofu

#### Directory Structure

```
terraform/
├── accounts/
│   ├── data-sandbox/          # Main data-sandbox infrastructure
│   └── ctl-databricks/        # Databricks workspace infrastructure
│       ├── ctl-dev/           # Dev workspace
│       ├── ctl-external-contractors/  # External contractors workspace
│       └── shared-infrastructure/     # Shared Databricks resources
├── bootstrap/                 # S3 backend and deployment roles
├── modules/                   # Reusable Terraform modules
│   ├── databricks/            # Databricks-specific modules
│   ├── iam/                   # Cross-account IAM roles
│   ├── database/              # Database connection management
│   └── ...                    # Other modules
└── spacelift/                 # Spacelift stack configurations
    ├── data-sandbox/
    └── ctl-databricks/
```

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
aws-sso login --sso central-sso

# Then run tofu with the appropriate account credentials
aws-sso exec -A <account-id> -R <role-name> -- tofu plan
```

#### Formatting Code

Always format your Terraform files before committing:

```bash
# Format recursively
tofu fmt -recursive

# Or let pre-commit handle it automatically on commit
```

The pre-commit hook will automatically format Terraform files in the `terraform/` directory when you commit.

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

## Testing

### Infrastructure Testing

See [TESTING_GUIDE.md](TESTING_GUIDE.md) for comprehensive testing information.

### ECR Permissions Testing

Test ECR permissions for container registry access:

```bash
./scripts/test-ecr-permissions.sh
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

For debugging Terragrunt/Terraform issues:

```bash
TF_LOG=DEBUG terragrunt plan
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
aws sso login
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
- **Infrastructure as Code**: OpenTofu (Terraform) with Terragrunt for multi-environment management
- **CDC Pipelines**: Change Data Capture from various sources to Databricks

## Getting Help

- Check existing documentation in the `docs/` directory
- Review the main [README.md](../README.md)
- Ask your team for assistance with specific CTL infrastructure questions
- For AWS SSO access issues, contact the DevOps team

## Quick Reference

```bash
# AWS Login
export AWS_PROFILE=ctl-databricks-workspace-admin
aws sso login

# Terraform/OpenTofu workflow
cd terraform/accounts/data-sandbox
tofu init
tofu plan
tofu apply

# Format Terraform files
tofu fmt -recursive

# Install pre-commit hooks
pre-commit install

# Run pre-commit manually
pre-commit run --all-files
```

Welcome to the team! 🚀
