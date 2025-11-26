# DataOps CLI

A command-line toolbox for managing Databricks resources, AWS services, and Private AI deployments. This CLI streamlines common DataOps workflows including token validation, service principal auditing, cluster management, and deployment health monitoring.

## Table of Contents

- [Quick Start](#quick-start)
- [Available Commands](#available-commands)
- [Common Workflows](#common-workflows)
- [Troubleshooting](#troubleshooting)
- [Development](#development)

## Quick Start

### Prerequisites

Before using dataops-cli, ensure you have:

- **Go 1.23+** - For building the binary
- **Databricks CLI** - `pip install databricks-cli`
- **AWS CLI** - Configured with SSO profiles
- **Configuration Files**:
  - `~/.databrickscfg` - Databricks workspace profiles
  - `~/.aws/config` - AWS SSO profiles

### Installation

The compiled binary is **not** included in version control. You must build it locally:

```bash
# Clone the hermes repository
git clone https://github.com/CrisisTextLine/hermes.git
cd hermes/dataops-cli

# Build the binary
make build

# Verify installation
./dataops-cli --version
```

### Optional: Install Globally

To use `dataops-cli` from anywhere:

```bash
# Copy to your local bin
mkdir -p ~/bin
cp dataops-cli ~/bin/
chmod +x ~/bin/dataops-cli

# Add to PATH (if not already present)
# For bash:
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc

# For zsh:
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc

# Verify
dataops-cli --version
```

## Available Commands

### Global Flags

All commands support these flags:

- `--debug, -d` - Enable detailed debug logging
- `--output, -o` - Output format: `text` or `json` (default: `text`)
- `--verbose, -v` - Enable verbose output
- `--help, -h` - Show help information

### Databricks Commands

#### `databricks login`

Authenticate with a Databricks workspace using the Databricks CLI.

```bash
dataops-cli databricks login --profile ctl-dev

# Or using short flag
dataops-cli databricks login -p ctl-dev
```

**Flags:**
- `--profile, -p` - Databricks profile name from `~/.databrickscfg` (required)

---

#### `workspace-token validate`

Validate that a Databricks token stored in AWS Secrets Manager is valid and working. Automatically discovers the correct Databricks profile from the workspace host.

```bash
dataops-cli workspace-token validate \
  --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
  --aws-profile ctl-databricks-dev-rw
```

**Flags:**
- `--secret-name` - AWS Secrets Manager secret name (required)
- `--aws-profile` - AWS profile from `~/.aws/config` (required)

**Use Case:** Verify tokens before Terraform runs to prevent deployment failures.

---

#### `databricks service-principal report`

Generate a comprehensive audit report for a Databricks service principal, including permissions, jobs, clusters, Unity Catalog grants, and secret scope access.

```bash
# By application ID
dataops-cli databricks service-principal report \
  --application-id a1b2c3d4-e5f6-7890-abcd-ef1234567890 \
  --profile ctl-dev

# By display name
dataops-cli databricks service-principal report \
  --display-name "my-service-principal" \
  --profile ctl-dev

# JSON output
dataops-cli databricks service-principal report \
  --display-name "my-service-principal" \
  --profile ctl-dev \
  --output json
```

**Flags:**
- `--application-id` - Service principal UUID (mutually exclusive with `--display-name`)
- `--display-name` - Service principal name (mutually exclusive with `--application-id`)
- `--profile, -p` - Databricks profile from `~/.databrickscfg` (required)

**Use Case:** Audit service principal permissions before decommissioning or troubleshooting access issues.

---

#### `databricks cluster report`

List all clusters created with a specific cluster policy, including custom tags and optionally AWS costs.

```bash
# By policy name
dataops-cli databricks cluster report \
  --policy-name "my-policy" \
  --profile ctl-dev

# By policy ID
dataops-cli databricks cluster report \
  --policy-id 1234567890ABCDEF \
  --profile ctl-dev

# Include terminated clusters
dataops-cli databricks cluster report \
  --policy-name "my-policy" \
  --profile ctl-dev \
  --include-terminated

# Include AWS costs
dataops-cli databricks cluster report \
  --policy-name "my-policy" \
  --profile ctl-dev \
  --aws-profile my-aws-profile
```

**Flags:**
- `--policy-name` - Cluster policy name (mutually exclusive with `--policy-id`)
- `--policy-id` - Cluster policy ID (mutually exclusive with `--policy-name`)
- `--profile, -p` - Databricks profile from `~/.databrickscfg` (required)
- `--aws-profile` - AWS profile for fetching EC2 costs (optional)
- `--include-terminated` - Include terminated clusters in report (default: false)

**Use Case:** Track cluster usage, compliance with organizational policies, and monitor costs.

---

### Private AI Commands

#### `private-ai health`

Generate a comprehensive health report for a Private AI ECS deployment, including service status, task health, load balancer checks, and configuration validation.

```bash
dataops-cli private-ai health \
  --environment ctl-dev

# JSON output for programmatic parsing
dataops-cli private-ai health \
  --environment ctl-prod \
  --output json

# With custom AWS profile
dataops-cli private-ai health \
  --environment ctl-dev \
  --aws-profile my-profile
```

**Flags:**
- `--environment, -e` - Environment name: `ctl-dev`, `ctl-prod`, or `ctl-external-contractors` (required)
- `--aws-profile, -p` - AWS profile (optional, overrides environment default)
- `--region, -r` - AWS region (default: `us-east-1`)

**Use Case:** Quickly diagnose deployment issues or verify post-deployment health.

---

#### `private-ai compare`

Compare Private AI configurations across multiple environments to identify discrepancies.

```bash
dataops-cli private-ai compare \
  --environments ctl-dev,ctl-prod

# Compare all three environments
dataops-cli private-ai compare \
  --environments ctl-dev,ctl-prod,ctl-external-contractors

# With custom AWS profile
dataops-cli private-ai compare \
  --environments ctl-dev,ctl-prod \
  --aws-profile my-custom-profile
```

**Flags:**
- `--environments, -e` - Comma-separated environment names (required)
- `--aws-profile, -p` - AWS profile (optional)
- `--region, -r` - AWS region (default: `us-east-1`)

**Use Case:** Ensure configuration parity across environments or validate promotion changes.

---

### Utility Commands

#### `version`

Display version information.

```bash
dataops-cli version

# JSON format
dataops-cli version --output json
```

## Common Workflows

### Validating Tokens Before Terraform Apply

```bash
# Check if the token is valid
dataops-cli workspace-token validate \
  --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
  --aws-profile ctl-databricks-dev-rw

# If valid, proceed with Terraform
terraform apply
```

### Auditing Service Principal Permissions

```bash
# Generate full report
dataops-cli databricks service-principal report \
  --display-name "terraform-service-principal" \
  --profile ctl-prod

# Export to JSON for documentation
dataops-cli databricks service-principal report \
  --display-name "terraform-service-principal" \
  --profile ctl-prod \
  --output json > sp-audit-$(date +%Y%m%d).json
```

### Checking Private AI Deployment Health

```bash
# Quick health check
dataops-cli private-ai health --environment ctl-prod

# Compare environments after deployment
dataops-cli private-ai compare --environments ctl-dev,ctl-prod
```

### Listing Clusters by Policy

```bash
# Find all clusters using a specific policy
dataops-cli databricks cluster report \
  --policy-name "my-policy" \
  --profile ctl-dev

# Filter running clusters with jq
dataops-cli databricks cluster report \
  --policy-name "my-policy" \
  --profile ctl-dev \
  --output json | jq '.clusters[] | select(.state == "RUNNING")'
```

## Troubleshooting

### Common Issues

#### "databricks CLI not found"

Install the Databricks CLI:
```bash
pip install databricks-cli
```

#### "AWS authentication failed"

Login to AWS SSO:
```bash
aws sso login --profile your-profile
```

#### "Profile not configured"

Add the profile to `~/.databrickscfg`:
```bash
databricks auth login --profile profile-name
```

#### "Invalid access token"

The token may have expired. Validate it:
```bash
dataops-cli workspace-token validate \
  --secret-name your-secret-name \
  --aws-profile your-aws-profile
```

### Debug Mode

Enable detailed logging for troubleshooting:

```bash
dataops-cli --debug workspace-token validate \
  --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
  --aws-profile ctl-databricks-dev-rw
```

### Getting Help

View command-specific help:
```bash
dataops-cli --help
dataops-cli databricks --help
dataops-cli databricks service-principal report --help
dataops-cli workspace-token --help
```

## Development

### Project Structure

```
dataops-cli/
├── cmd/                       # CLI commands (Cobra)
│   ├── root.go               # Root command & global flags
│   ├── auth.go               # Databricks authentication
│   ├── workspace-token-validate.go
│   ├── service-principal-report.go
│   ├── cluster-report.go
│   ├── private-ai.go
│   ├── private-ai-health.go
│   ├── private-ai-compare.go
│   └── version.go
├── services/
│   ├── aws/                  # AWS SDK integrations
│   ├── databricks/           # Databricks API client
│   ├── privateai/            # Private AI health checks
│   └── util/                 # Utilities (output, errors, parallel)
├── main.go
├── go.mod
├── Makefile
└── docs/README.md
```

### Building from Source

```bash
# Using Make (recommended)
make build

# Or with Go directly
go build -o dataops-cli main.go
```

### Running Tests

```bash
# Run all tests
go test ./...

# Run tests with coverage
go test -cover ./...

# Run specific package tests
go test ./services/databricks/
```

### Local Development Workflow

1. **Clone and setup**:
   ```bash
   git clone https://github.com/CrisisTextLine/hermes.git
   cd hermes/dataops-cli
   ```

2. **Create a feature branch**:
   ```bash
   git checkout -b feature/your-feature-name
   ```

3. **Install dependencies**:
   ```bash
   go mod download
   ```

4. **Make changes and build**:
   ```bash
   # Edit code
   make build
   
   # Test your changes
   ./dataops-cli your-command --help
   ```

5. **Run tests**:
   ```bash
   go test ./...
   ```

6. **Commit and push**:
   ```bash
   git add .
   git commit -m "Description of changes"
   git push origin feature/your-feature-name
   ```

### Adding a New Command

1. Create a new file in `cmd/` (e.g., `cmd/my-command.go`)
2. Define the command using Cobra
3. Register it with `rootCmd.AddCommand()` in the `init()` function
4. Add service logic in `services/`
5. Add tests
6. Update this README

## Security Considerations

- **Tokens are never logged** - Sensitive data is masked in output
- **Memory safety** - Tokens are cleared from memory after use
- **AWS credential chain** - Uses standard AWS SDK authentication
- **No token persistence** - Tokens are retrieved on-demand via Databricks CLI

## Support

For issues or questions:
1. Check the [Troubleshooting](#troubleshooting) section
2. Use `--debug` flag for detailed error information
3. Contact the DataOps team

---

**Note**: This tool is part of the hermes monorepo. The compiled binary is excluded from version control - all developers must build locally.
