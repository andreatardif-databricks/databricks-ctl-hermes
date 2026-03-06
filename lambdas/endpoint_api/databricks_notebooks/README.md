# Databricks Notebooks — Databricks Connect Development

This project lets the AI team develop locally in VS Code while running code against a remote Databricks cluster, using [Databricks Connect](https://docs.databricks.com/en/dev-tools/databricks-connect/index.html) and the [Databricks VS Code extension](https://docs.databricks.com/en/dev-tools/vscode-ext/index.html).

## Prerequisites

- [uv](https://docs.astral.sh/uv/getting-started/installation/) — Python package manager
- [VS Code](https://code.visualstudio.com/) with the `code` CLI available in PATH
- Access to a Databricks workspace and a running cluster

## Quick Start

```bash
cd lambdas/endpoint_api/databricks_notebooks

# 1. Install dependencies + Databricks VS Code extension
make setup

# 2. Open VS Code in this directory
code .

# 3. Configure Databricks authentication
make databricks-configure

# 4. Validate the connection
make databricks-validate
```

## Databricks Extension Setup

After `make setup` installs the extension, open VS Code and:

1. Click the **Databricks icon** in the sidebar
2. Select your workspace from `databricks.yml` (defaults to `ctl-datascience`)
3. Choose or attach a cluster to run code against
4. Set the Python interpreter to `.venv/bin/python` (the local venv created by `make setup`)

The extension will use the authentication configured via `make databricks-configure` (or `databricks auth login`).

## Authentication

Databricks Connect requires authentication. Options:

| Method | Command |
|---|---|
| OAuth (recommended) | `make databricks-configure` (runs `databricks auth login`) |
| Personal Access Token | Set `DATABRICKS_TOKEN` env var and `DATABRICKS_HOST` |
| Databricks CLI profile | Configure via `~/.databrickscfg` |

See [Databricks auth docs](https://docs.databricks.com/en/dev-tools/auth/index.html) for details.

## Available Make Targets

```
make help                  Show available targets
make setup                 First-time dev environment setup (uv + Databricks extension)
make sync                  Re-sync deps after pulling changes
make databricks-configure  Configure Databricks Connect (interactive)
make databricks-validate   Validate Databricks Connect session
make lint                  Run ruff linter with auto-fix
make format                Apply ruff formatting
make check                 Run lint + format check (no auto-fix)
make clean                 Remove generated files
```

## Workflow

1. **Develop locally** in VS Code with full access to linting, formatting, and terminal
2. **Run/test against Databricks** using the Databricks extension or Databricks Connect API
3. **Use repo guardrails** — `make lint`, `make format`, `make check` — before committing
4. Commit and push from your local terminal with pre-commit hooks enforced

## Cluster Requirements

The Databricks cluster must run **DBR 13.3 LTS or later** (Python 3.11) to be compatible with `databricks-connect`. The `pyproject.toml` pins Python 3.11.11 to match the cluster runtime.
