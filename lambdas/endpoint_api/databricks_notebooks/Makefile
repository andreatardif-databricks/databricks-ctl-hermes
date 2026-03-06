.DEFAULT_GOAL := help

.PHONY: help setup sync databricks-configure lint format check clean

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-25s\033[0m %s\n", $$1, $$2}'

setup: ## First-time dev environment setup (uv + Databricks extension)
	@command -v uv >/dev/null 2>&1 || { echo "Error: uv is not installed. Install it with:"; echo "  curl -LsSf https://astral.sh/uv/install.sh | sh"; echo "or:"; echo "  brew install uv"; exit 1; }
	@command -v code >/dev/null 2>&1 || { echo "Error: VS Code CLI (code) not found."; echo "  Open VS Code > Cmd+Shift+P > 'Shell Command: Install code command in PATH'"; exit 1; }
	uv sync --group dev
	@echo ""
	@echo "Installing VS Code Databricks extension..."
	code --install-extension databricks.databricks --force
	@echo ""
	@echo "Setup complete! Next steps:"
	@echo "  1. Open VS Code in this directory: code ."
	@echo "  2. Run 'make databricks-configure' or configure via the Databricks extension sidebar"
	@echo "  3. See README.md for full details"

sync: ## Re-sync deps after pulling changes
	uv sync --group dev

databricks-configure: ## Configure Databricks Connect (interactive)
	@echo "Configuring Databricks Connect..."
	@echo "You will need:"
	@echo "  - Your Databricks workspace URL (from databricks.yml)"
	@echo "  - A cluster ID to connect to"
	@echo "  - A personal access token (or OAuth via 'databricks auth login')"
	@echo ""
	uv run databricks auth login
	@echo ""
	@echo "Run 'make databricks-validate' to verify your connection."

databricks-validate: ## Validate Databricks Connect session
	uv run python -c "from databricks.connect import DatabricksSession; spark = DatabricksSession.builder.getOrCreate(); print('Connected to:', spark.conf.get('spark.databricks.clusterUsageTags.clusterName')); spark.stop()"

lint: ## Run ruff linter with auto-fix
	uv run ruff check --fix .

format: ## Apply ruff formatting
	uv run ruff format .

check: ## Run lint + format check (no auto-fix)
	uv run ruff check .
	uv run ruff format --check .

clean: ## Remove generated files
	rm -rf .venv .ruff_cache __pycache__
