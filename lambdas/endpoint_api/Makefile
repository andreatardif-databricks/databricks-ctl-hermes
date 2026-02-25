.DEFAULT_GOAL := help

.PHONY: help setup sync lint format test check clean

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

setup: ## First-time dev environment setup
	@command -v uv >/dev/null 2>&1 || { echo "Error: uv is not installed. Install it with:"; echo "  curl -LsSf https://astral.sh/uv/install.sh | sh"; echo "or:"; echo "  brew install uv"; exit 1; }
	uv sync --group dev
	cd ../.. && uv run --project lambdas/endpoint_api pre-commit install

sync: ## Re-sync deps after pulling changes
	uv sync --group dev

lint: ## Run ruff linter with auto-fix
	uv run ruff check --fix .

format: ## Apply ruff formatting
	uv run ruff format .

test: ## Run test suite
	uv run pytest

check: ## Mirror CI: lint + format check + tests (no auto-fix)
	uv run ruff check .
	uv run ruff format --check .
	uv run pytest

clean: ## Remove generated files
	rm -rf .venv .pytest_cache .ruff_cache __pycache__
