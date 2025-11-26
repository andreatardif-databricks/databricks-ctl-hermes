# DataOps CLI

A Go-based CLI tool for validating Databricks workspace tokens stored in AWS Secrets Manager. This tool helps automate token validation workflows to prevent Spacelift plan failures due to invalid or expired tokens.

## Installation

### Prerequisites
- Go 1.23+ installed
- Databricks CLI installed (`pip install databricks-cli`)
- AWS CLI configured with appropriate profiles
- Databricks profiles configured in `~/.databrickscfg`

### Build from Source

**Important Note**: The compiled binary is not included in version control. All developers must build the binary locally after cloning the repository.

```bash
# Clone the hermes repository
git clone https://github.com/CrisisTextLine/hermes.git
cd hermes

# Navigate to dataops-cli directory
cd dataops-cli

# Build the binary using Make (recommended)
make build

# OR build manually with Go
go build -o dataops-cli main.go
```

### Install Globally
```bash
# Build the binary
make build

# Create ~/bin directory if it doesn't exist
mkdir -p ~/bin

# Copy binary to ~/bin
cp dataops-cli ~/bin/
chmod +x ~/bin/dataops-cli

# Add ~/bin to your PATH if not already present
# For bash users:
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc

# For zsh users:
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

### Verify Installation
```bash
dataops-cli --version
dataops-cli --help
```

The DataOps CLI provides robust validation for Databricks workspace tokens stored in AWS Secrets Manager. This tool automatically determines the appropriate Databricks profile from the workspace host and validates that stored tokens are functional, helping detect expired, revoked, or out-of-sync tokens before they cause deployment failures.

## Architecture

### High-Level Architecture

```mermaid
graph TD
    User[User] -->|Runs Command| CLI[DataOps CLI (Cobra)]
    CLI -->|Parses Flags| CMD[Command Handler]
    CMD -->|Init Client| Client[Databricks Client]
    CMD -->|Execute Logic| Service[Service Layer]
    Service -->|API Calls| Databricks[Databricks API]
    Service -->|Return Data| CMD
    CMD -->|Format Output| Output[Console/JSON]
```

### Service Principal Report Flow

The Service Principal Report command uses parallel execution to efficiently gather data from multiple Databricks APIs.

```mermaid
sequenceDiagram
    participant User
    participant CMD as Command (cmd/)
    participant SP as ServicePrincipal (services/databricks)
    participant Parallel as ParallelExecutor (services/util)
    participant API as Databricks API

    User->>CMD: service-principal report
    CMD->>SP: GetServicePrincipalReport()
    
    par Fetch Data
        SP->>API: Get SP Details (SCIM)
        SP->>API: List Groups
        SP->>API: List Entitlements
        SP->>API: List Jobs
        SP->>API: List Clusters
        SP->>API: List Secret Scopes
    end

    SP->>SP: getCatalogGrants()
    SP->>API: List Catalogs
    SP->>SP: Filter Catalogs (Profile Match)
    
    loop Parallel Execution (Catalogs)
        SP->>Parallel: Execute(Catalogs)
        Parallel->>API: Get Catalog Permissions
        Parallel->>API: List Schemas
        
        loop Parallel Execution (Schemas)
            Parallel->>API: Get Schema Permissions
        end
    end

    Parallel-->>SP: Return Grants
    SP-->>CMD: Return Complete Report
    CMD->>User: Print Report (Text/JSON)
```

### Project Structure

```
dataops-cli/
│
├── cmd/                          # CLI Commands (Cobra)
│   ├── root.go                   # Root command & global flags
│   ├── service-principal-report.go # Service principal report command
│   ├── workspace-token-validate.go # Workspace token validate command
│   └── version.go                # Version command
│
├── services/
│   ├── aws/                      # AWS service integrations
│   │   ├── client.go             # AWS SDK client & profiles
│   │   ├── profiles.go           # AWS profile management
│   │   └── secrets.go            # Secrets Manager operations
│   │
│   ├── databricks/               # Databricks service integrations
│   │   ├── auth.go               # Authentication & token retrieval
│   │   ├── client.go             # HTTP client for API calls
│   │   ├── config.go             # Databricks config parsing & profile lookup
│   │   ├── service_principal.go  # Service principal reporting logic
│   │   └── validator.go          # Token validation
│   │
│   └── util/                     # Utility functions
│       ├── errors.go             # Custom error types and handling
│       ├── output.go             # Formatted output (emoji, colors)
│       └── parallel.go           # Parallel execution utilities
│
├── main.go                       # Application entry point
├── go.mod                        # Go module definition
└── docs/README.md                # This file
```

## Features

### ✅ Implemented
- **AWS SSO Authentication**: Automatic SSO login before AWS operations
- **Automatic Profile Discovery**: Determines Databricks profile from workspace host in AWS secret
- **Token Validation**: Validates that stored tokens work against Databricks API
- **Service Principal Reporting**: Comprehensive reports on service principals including permissions, jobs, clusters, and secret scopes
    - **Parallel Execution**: Optimized performance using concurrent API calls
    - **Smart Filtering**: Automatically filters catalogs based on profile name
- **AWS Integration**: Full Secrets Manager support with SSO authentication
- **Databricks Integration**: Authentication via databricks-cli with token caching
- **Multiple Output Formats**: Text and JSON output support
- **Comprehensive Error Handling**: Detailed error messages with suggestions
- **Token Caching**: In-memory caching of Databricks tokens (5-minute expiry)
- **Debug Mode**: Detailed logging for troubleshooting

### 🚧 Planned Features
- **Token Update**: Automated token rotation (planned for future release)
- **Batch Operations**: Validate multiple tokens at once
- **Token Inventory**: List all tokens and their expiry status
- **Slack/Email Notifications**: Alert on token expiry or validation failures

## Usage Examples

### Validate Workspace Token
```bash
dataops-cli workspace-token validate \
  --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
  --aws-profile ctl-databricks-dev-rw
```

### Service Principal Report
```bash
# Report by application ID
dataops-cli service-principal report \
  --application-id a1b2c3d4-e5f6-7890-abcd-ef1234567890 \
  --databricks-profile ctl-dev

# Report by display name
dataops-cli service-principal report \
  --display-name "my-service-principal" \
  --databricks-profile ctl-dev

# JSON output
dataops-cli service-principal report \
  --application-id a1b2c3d4-e5f6-7890-abcd-ef1234567890 \
  --databricks-profile ctl-dev \
  --output json

# Specific sections only
dataops-cli service-principal report \
  --display-name "my-service-principal" \
  --databricks-profile ctl-dev \
  --sections basic,jobs,clusters
```

### JSON Output
```bash
dataops-cli workspace-token validate \
  --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
  --aws-profile ctl-databricks-dev-rw \
  --output json
```

### Debug Mode
```bash
dataops-cli --debug workspace-token validate \
  --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
  --aws-profile ctl-databricks-dev-rw
```

## Command Reference

### Global Flags
- `--debug, -d`: Enable debug output with detailed logging
- `--output, -o string`: Output format: text or json (default "text")
- `--verbose, -v`: Enable verbose output
- `--help, -h`: Show help information
- `--version`: Show version information

### Workspace Token Commands

#### `workspace-token validate`
Validate a Databricks workspace token stored in AWS Secrets Manager and verify that the token actually works against the Databricks API. The command automatically determines the Databricks profile by looking up the workspace host from the AWS secret in your ~/.databrickscfg file.

```bash
dataops-cli workspace-token validate \
  --secret-name <secret-name> \
  --aws-profile <aws-profile>
```

**Flags:**
- `--secret-name`: AWS Secrets Manager secret name (required)
- `--aws-profile`: AWS profile name from ~/.aws/config (required)

**Example Output:**
```bash
🚀 Step 0: Checking AWS authentication
✅ Already authenticated with AWS
🚀 Step 1: Getting AWS secret
✅ Retrieved AWS secret
  Workspace Host: https://dbc-e9387fef-8cf9.cloud.databricks.com
🚀 Step 2: Finding Databricks profile
✅ Found Databricks profile: ctl-dev
🚀 Step 3: Validating stored token
✅ ✅ Stored token is VALID
ℹ️ Validation Summary:
  Databricks Profile   : ctl-dev
  AWS Profile          : ctl-databricks-dev-rw
  Secret Name          : databricks/workspace-tf-tokens/ctl-dev-us-east-1
  Workspace Host       : https://dbc-e9387fef-8cf9.cloud.databricks.com
  Stored Token Status  : Valid
  Status               : Token is working and can be used for API access
✅ Token validation completed successfully!
```

### Service Principal Commands

#### `service-principal report`
Generate a comprehensive report for a Databricks service principal including basic details, permissions, jobs, clusters, and secret scope access. The service principal can be identified by either its application ID (UUID) or display name.

```bash
# By application ID
dataops-cli service-principal report \
  --application-id <application-id> \
  --databricks-profile <databricks-profile>

# By display name
dataops-cli service-principal report \
  --display-name <display-name> \
  --databricks-profile <databricks-profile>
```

**Flags:**
- `--application-id`: Application ID (UUID) of the service principal (mutually exclusive with `--display-name`)
- `--display-name`: Display name of the service principal (mutually exclusive with `--application-id`)
- `--databricks-profile`: Databricks profile name from ~/.databrickscfg (required)
- `--sections`: Comma-separated list of sections to include: `basic`, `permissions`, `jobs`, `clusters`, `secrets` (default: all)

**Example Output:**
```bash
═══════════════════════════════════════════════
  Service Principal Report
═══════════════════════════════════════════════

🚀 Step 1: Loading Databricks profile
✅ Loaded Databricks profile: ctl-dev
  Workspace Host       : https://dbc-xxx.cloud.databricks.com
───────────────────────────────────────────────

🚀 Step 2: Connecting to Databricks
✅ Connected to Databricks workspace
───────────────────────────────────────────────

🚀 Step 3: Gathering service principal information
Looking up by Application ID: a1b2c3d4-e5f6-7890-abcd-ef1234567890
✅ Report generated successfully
───────────────────────────────────────────────

▶ SERVICE PRINCIPAL DETAILS
───────────────────────────────────────────────
  ID                   : 123456789
  Application ID       : a1b2c3d4-e5f6-7890-abcd-ef1234567890
  Display Name         : my-service-principal
  Active               : true
  Workspace Host       : https://dbc-xxx.cloud.databricks.com
  Report Generated     : 2025-11-20T02:58:13Z

▶ JOBS (2)
───────────────────────────────────────────────
  • Daily ETL Pipeline
  • Data Quality Check

▶ CLUSTERS (1)
───────────────────────────────────────────────
  • Analytics Cluster (RUNNING)
    ID: 0123-456789-abc123

▶ SECRET SCOPES (2)
───────────────────────────────────────────────
  • production-secrets (READ)
  • api-keys (MANAGE)

▶ CATALOGS (2)
───────────────────────────────────────────────
  • ctl_dev_bronze
    Privileges: ALL_PRIVILEGES
  • ctl_dev_silver
    Privileges: SELECT, USE_CATALOG

▶ SCHEMAS (1)
───────────────────────────────────────────────
  • ctl_dev_bronze.raw
    Privileges: SELECT, USE_SCHEMA

✅ Service principal report completed successfully!
```

## Configuration

### Databricks Configuration (`~/.databrickscfg`)

```ini
[ctl-dev]
host      = https://dbc-abc123-def.cloud.databricks.com/
auth_type = databricks-cli

[ctl-external-contractors]
host      = https://dbc-54cc3f2b-a776.cloud.databricks.com/
auth_type = databricks-cli

[ctl-prod]
host      = https://dbc-xyz789-ghi.cloud.databricks.com/
auth_type = databricks-cli
```

### AWS Configuration (`~/.aws/config`)

```ini
[profile ctl-databricks-dev-rw]
sso_start_url = https://crisis-text-line.awsapps.com/start
sso_region = us-east-1
sso_account_id = 135624721198
sso_role_name = DatabricksDevReadWrite
region = us-east-1
output = json
```

## Secret Formats Supported

The CLI supports multiple Databricks secret formats in AWS Secrets Manager:

### Workspace Token Format
```json
{
  "workspace_host": "https://dbc-xxx.cloud.databricks.com",
  "workspace_token": "dapi..."
}
```

### Service Principal Format
```json
{
  "host": "https://dbc-xxx.cloud.databricks.com",
  "token": "dapid...",
  "application_id": "xxx-xxx-xxx"
}
```

## Data Flow

### Token Validate Flow

```
┌─────────┐
│  User   │
└────┬────┘
     │
     │ dataops-cli workspace-token validate \
     │   --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
     │   --aws-profile ctl-databricks-dev-rw
     │
     ▼
┌────────────────────────────────────────────────────────────┐
│  cmd/workspace-token-validate.go                           │
│  • Parse flags                                             │
│  • Validate required parameters                            │
└────┬───────────────────────────────────────────────────────┘
     │
     ▼
┌────────────────────────────────────────────────────────────┐
│  Step 0: Check AWS Authentication                          │
│  • Run 'aws sts get-caller-identity --profile <aws-profile>'│
│  • If fails, run 'aws sso login --profile <aws-profile>'   │
│  • Handle browser-based authentication if needed           │
└────┬───────────────────────────────────────────────────────┘
     │
     ▼
┌────────────────────────────────────────────────────────────┐
│  Step 1: Get AWS Secret                                     │
│  • Connect to AWS Secrets Manager                           │
│  • Retrieve secret by name                                  │
│  • Extract workspace_host and token                         │
└────┬───────────────────────────────────────────────────────┘
     │
     ▼
┌────────────────────────────────────────────────────────────┐
│  Step 2: Find Databricks Profile                           │
│  • Parse ~/.databrickscfg                                   │
│  • Match workspace_host to profile                          │
│  • Return profile name                                      │
└────┬───────────────────────────────────────────────────────┘
     │
     ▼
┌────────────────────────────────────────────────────────────┐
│  Step 3: Validate Stored Token                             │
│  • Make API call to Databricks                             │
│  • Verify token works against workspace                    │
│  • Report validation status                                │
└────────────────────────────────────────────────────────────┘
```

## Error Handling

The CLI provides comprehensive error handling with actionable suggestions:

### Authentication Errors
```
❌ Failed to get Databricks token: authentication failed for profile "ctl-dev"
Suggestion: Run 'databricks auth login --profile ctl-dev' to authenticate
```

### Invalid Tokens
```
❌ Stored token is INVALID: [AUTH] token is invalid or expired
Suggestion: The token may have expired or been revoked. Generate a new token.
```

### AWS Errors
```
❌ Failed to get AWS secret: operation error Secrets Manager: GetSecretValue
Suggestion: Verify the secret exists and you have permissions
```

## Security Considerations

- **Token Handling**: Tokens are never logged or persisted to disk
- **Memory Safety**: Sensitive data is cleared from memory after use
- **Secure Comparison**: Constant-time comparison prevents timing attacks
- **AWS Credentials**: Uses AWS SDK credential chain (SSO, environment, etc.)
- **Databricks Auth**: Leverages official databricks-cli authentication

## Troubleshooting

### Common Issues

#### "databricks CLI not found"
```bash
pip install databricks-cli
```

#### "Invalid access token" in Spacelift
The token in AWS Secrets Manager has expired. Use `dataops-cli workspace-token validate` to verify, then update the secret with a valid token.

#### "Profile not configured"
Add the profile to `~/.databrickscfg`:
```ini
[profile-name]
host = https://dbc-xxx.cloud.databricks.com
auth_type = databricks-cli
```

#### AWS SSO Issues
```bash
aws sso login --profile your-profile
```

### Debug Mode
Use `--debug` flag for detailed logging:
```bash
dataops-cli --debug workspace-token validate --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 --aws-profile ctl-databricks-dev-rw
```

## Development

### Building
```bash
# Using Make (recommended)
make build

# OR using Go directly
go build -o dataops-cli main.go
```

### Testing
```bash
go test ./...
```

### Local Development Setup

When working on dataops-cli within the hermes monorepo:

1. **Clone the repository**:
   ```bash
   git clone https://github.com/CrisisTextLine/hermes.git
   cd hermes
   ```

2. **Switch to your development branch**:
   ```bash
   git checkout -b your-feature-branch
   ```

3. **Navigate to dataops-cli**:
   ```bash
   cd dataops-cli
   ```

4. **Install Go dependencies**:
   ```bash
   go mod download
   ```

5. **Build and test**:
   ```bash
   make build
   ./dataops-cli --version
   ```

6. **Make changes and rebuild**:
   ```bash
   # After making code changes
   make build
   
   # Run tests
   go test ./...
   ```

**Note**: The `dataops-cli` binary is gitignored. Each developer builds their own binary locally.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Run `go test ./...`
6. Submit a pull request

## License

[To be determined]

## Implementation Details

### ✅ Completed Phases

#### Phase 1: Foundation & Configuration
- ✅ Go module with required dependencies (AWS SDK v2, Cobra, etc.)
- ✅ Configuration parsers for `~/.databrickscfg` and `~/.aws/config`
- ✅ Utility package with formatted output, error handling, and emoji support
- ✅ Unit tests for service packages

#### Phase 2: Databricks Integration  
- ✅ Authentication via databricks-cli with token caching (5-minute expiry)
- ✅ HTTP client wrapper for API calls with timeout handling
- ✅ Token validation using Databricks SCIM API endpoints
- ✅ Unit tests for Databricks operations

#### Phase 3: AWS Integration
- ✅ AWS SDK v2 client with profile support and SSO authentication
- ✅ Secrets Manager read operations with JSON parsing
- ✅ Support for both workspace token and service principal secret formats
- ✅ Unit tests for AWS operations

#### Phase 4: CLI Commands
- ✅ `dataops-cli workspace-token validate` - Validates workspace tokens with comprehensive checking
- ✅ AWS authentication check (SSO login if needed)
- ✅ Automatic Databricks profile discovery from workspace host
- ✅ Root command with global flags (--debug, --output, --verbose)
- ✅ Version command with build information and JSON support
- ✅ Comprehensive help documentation and error messages

### 🚧 Planned Features
- **Token Update**: Automated token rotation and secret updates
- **Batch Operations**: Validate multiple tokens in a single command
- **Token Inventory**: List all tokens and their validation status
- **Notifications**: Slack/email alerts for token expiry or validation failures
- **Configuration File**: Support for `.dataops-cli.yaml` config file

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Run `go test ./...`
6. Submit a pull request

## License

[To be determined]

---

**Note**: This is a living document and will be updated as the project evolves.
