# AWS Configuration Setup Guide

**NOTE:** Please note that this is ONLY useful for team members who are doing deployments in multiple environments simultaneously. For most of the `data-eng` work, what we have with `export AWS_PROFILE` and `aws sso login`

This guide helps you set up dual AWS configuration management to work with both native AWS SSO (for isolated account access) and devops-cli (for bulk DevOps operations).

## Overview

You'll maintain two separate AWS configurations:

- **Native AWS SSO**: For regular development work with granular, per-account control
- **DevOps CLI**: For infrastructure work requiring access to all 28 AWS accounts simultaneously

## Prerequisites

- macOS with Homebrew installed
- Go 1.22+ installed
- Git configured with SSH access to GitHub
- Access to Crisis Text Line AWS SSO (https://d-906787ab29.awsapps.com/start)

## Step 1: Install devops-cli

### Configure Go for Private Repositories

```bash
# Set GOPRIVATE for Crisis Text Line repos
go env -w GOPRIVATE='github.com/CrisisTextLine/*'

# Configure Git to use SSH for GitHub
git config --global url."git@github.com:".insteadOf "https://github.com/"
```

### Install the CLI

```bash
# Install devops-cli
go install github.com/CrisisTextLine/devops-cli@latest

# Verify installation
devops-cli version
```

## Step 2: Initial AWS SSO Setup

Run the AWS login command to install dependencies and create initial configs:

```bash
devops-cli aws login
```

This will:
1. Prompt to install `aws-sso-cli` via Homebrew (answer 'Y')
2. Create `~/.aws/config` with devops-cli configuration
3. Create `~/.aws-sso/config.yaml`
4. Attempt to authenticate (will fail initially - this is expected)

### Complete Initial Authentication

```bash
# Login to AWS SSO manually first
aws-sso login --sso central-sso
```

This opens your browser to authenticate. After completing the browser login, run:

```bash
# Now run devops-cli login again
devops-cli aws login
```

You should see successful authentication to all 28 AWS profiles.

## Step 3: Set Up Configuration Switcher

### Create the Switcher Script

```bash
cat > ~/.aws/switch-aws-config.sh << 'EOF'
#!/bin/bash
# Switch between native AWS SSO and aws-sso-cli configs

case "$1" in
  native|sso)
    if [ -f ~/.aws/config.native ]; then
      cp ~/.aws/config.native ~/.aws/config
      echo "✓ Switched to native AWS SSO config"
      echo "  Use: export AWS_PROFILE=<profile> && aws sso login"
    else
      echo "✗ ~/.aws/config.native not found"
      exit 1
    fi
    ;;
  devops|cli)
    if [ -f ~/.aws/config.devops-cli ]; then
      cp ~/.aws/config.devops-cli ~/.aws/config
      echo "✓ Switched to devops-cli (aws-sso-cli) config"
      echo "  Use: devops-cli aws login"
    else
      echo "✗ ~/.aws/config.devops-cli not found"
      exit 1
    fi
    ;;
  save-native)
    cp ~/.aws/config ~/.aws/config.native
    echo "✓ Saved current config as native AWS SSO config"
    ;;
  save-devops)
    cp ~/.aws/config ~/.aws/config.devops-cli
    echo "✓ Saved current config as devops-cli config"
    ;;
  status)
    echo "Current config files:"
    echo "  Active:      ~/.aws/config"
    [ -f ~/.aws/config.native ] && echo "  Native SSO:  ~/.aws/config.native" || echo "  Native SSO:  [not saved]"
    [ -f ~/.aws/config.devops-cli ] && echo "  DevOps CLI:  ~/.aws/config.devops-cli" || echo "  DevOps CLI:  [not saved]"
    [ -f ~/.aws/config.backup ] && echo "  Backup:      ~/.aws/config.backup" || echo "  Backup:      [none]"
    echo ""
    echo "Current config type:"
    if grep -q "credential_process.*aws-sso process" ~/.aws/config 2>/dev/null; then
      echo "  Type: devops-cli (aws-sso-cli)"
    elif grep -q "sso_session" ~/.aws/config 2>/dev/null; then
      echo "  Type: native AWS SSO"
    else
      echo "  Type: unknown"
    fi
    ;;
  *)
    echo "Usage: bash ~/.aws/switch-aws-config.sh <command>"
    echo ""
    echo "Commands:"
    echo "  native | sso     - Switch to native AWS SSO config"
    echo "  devops | cli     - Switch to devops-cli config"
    echo "  save-native      - Save current config as native"
    echo "  save-devops      - Save current config as devops-cli"
    echo "  status           - Show current config status"
    ;;
esac
EOF

chmod +x ~/.aws/switch-aws-config.sh
```

### Add Shell Aliases

Add these to your `~/.zshrc`:

```bash
cat >> ~/.zshrc << 'EOF'

# AWS Config Switcher Aliases
alias aws-native='bash ~/.aws/switch-aws-config.sh native'
alias aws-devops='bash ~/.aws/switch-aws-config.sh devops'
alias aws-status='bash ~/.aws/switch-aws-config.sh status'
EOF

# Reload shell configuration
source ~/.zshrc
```

## Step 4: Save DevOps CLI Configuration

```bash
# Save the current devops-cli config
bash ~/.aws/switch-aws-config.sh save-devops
```

## Step 5: Create Native AWS SSO Configuration

### Get the Team's Native Config Template

Ask your team lead for the native AWS SSO config template, or use the standard team configuration.

The config should follow this format:

```ini
##########################################
# SSO Session Definitions (Global)      #
##########################################
[sso-session sso-administrator-access-yourname]
sso_start_url = https://d-906787ab29.awsapps.com/start/#
sso_region = us-east-1
sso_registration_scopes = sso:account:access

[sso-session sso-developer-yourname]
sso_start_url = https://d-906787ab29.awsapps.com/start/#
sso_region = us-east-1
sso_registration_scopes = sso:account:access

# ... (additional SSO sessions)

##########################################
# Account Profiles                       #
##########################################
[profile us-primary-sso-developer]
sso_session = sso-developer-yourname
sso_account_id = 703136292488
sso_role_name = sso-developer
region = us-east-1
output = json

# ... (additional profiles)
```

### Create Your Native Config

1. Copy the team's config template
2. Replace all instances of `<put your name here>` with your actual name
3. Save as `~/.aws/config.native`:

```bash
# Edit the file
nano ~/.aws/config.native

# Or if you have the content ready
cat > ~/.aws/config.native << 'EOF'
[paste your native config here]
EOF
```

## Step 6: Verify Setup

```bash
# Check configuration status
aws-status
```

You should see:
```
Current config files:
  Active:      ~/.aws/config
  Native SSO:  ~/.aws/config.native
  DevOps CLI:  ~/.aws/config.devops-cli

Current config type:
  Type: [current type]
```

## Daily Usage

### For Regular Development Work (Isolated Accounts)

```bash
# Switch to native AWS SSO
aws-native

# Set your target account
export AWS_PROFILE=us-primary-sso-developer

# Login to that specific account
aws sso login

# Use AWS CLI
aws s3 ls
aws ec2 describe-instances
```

### For DevOps/Infrastructure Work (All Accounts)

```bash
# Switch to devops-cli
aws-devops

# Login to all accounts
devops-cli aws login

# Use AWS CLI with specific profiles
aws s3 ls --profile shared-infra
aws ec2 describe-instances --profile uk-primary

# Run devops-cli commands
devops-cli iac check-consumers 'legacy-platform/platform-web-server'
devops-cli spacelift generate-stacks
```

### Check Current Configuration

```bash
# See which config is active
aws-status
```

## Available AWS Profiles

### DevOps CLI (28 profiles)

When using `aws-devops`, you have access to:

**Infrastructure Accounts:**
- `default`, `organization-head`, `security-tooling`, `security-logging`
- `terraform-test`, `infra-sandbox`, `shared-infra`, `innovation-sandbox`, `data-sandbox`

**US Accounts:**
- `us-primary`, `us-production`, `us-orchestration`, `us-staging`
- `crisistextline`, `prod`, `preprod`, `ctl-staging`

**Canada Accounts:**
- `ca-primary`, `ca-orchestration`, `ca-staging`

**Ireland Accounts:**
- `ie-primary`, `ie-orchestration`, `ie-staging`

**UK Accounts:**
- `uk-primary`, `uk-orchestration`, `uk-staging`

**Databricks:**
- `databricks-workspace`, `ctl-databricks`

### Native SSO (Per-Account Access)

With `aws-native`, you configure which accounts you need access to by setting up profiles with your SSO sessions. This gives you granular control and isolation.

## Troubleshooting

### "aws-sso not found" Error

```bash
# Install aws-sso-cli
brew install aws-sso-cli
```

### "Must run aws-sso login before aws-sso cache"

```bash
# Run initial SSO login
aws-sso login --sso central-sso

# Then try devops-cli again
devops-cli aws login
```

### Switching Doesn't Work

```bash
# Verify both configs exist
ls -la ~/.aws/config.*

# Check status
aws-status

# Manually switch if needed
cp ~/.aws/config.devops-cli ~/.aws/config  # For devops
cp ~/.aws/config.native ~/.aws/config      # For native
```

### "Session has expired" Errors

For native SSO:
```bash
aws sso login --profile your-profile
```

For devops-cli:
```bash
aws-devops
devops-cli aws login
```

## Best Practices

1. **Use native SSO for daily work**: More secure and isolated
2. **Use devops-cli for infrastructure tasks**: When you need multi-account access
3. **Check which config is active**: Run `aws-status` when unsure
4. **Keep configs backed up**: The switcher maintains separate files
5. **Re-authenticate regularly**: Both methods cache credentials with expiration

## Getting Help

- **DevOps CLI Issues**: Check the [devops-cli repository](https://github.com/CrisisTextLine/devops-cli)
- **AWS SSO Issues**: Contact your team lead or infrastructure team
- **Config Template**: Ask team members for the latest native SSO config

## Additional Resources

- [AWS SSO CLI Documentation](https://synfinatic.github.io/aws-sso-cli/)
- [Native AWS SSO Documentation](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sso.html)
- [DevOps CLI Commands](../README.md)
