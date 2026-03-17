# Development Guide

> A step-by-step guide for working on the ConvoSim Lambda codebase.
> No prior experience with these tools is assumed.

## Table of Contents

1. [One-time setup](#1-one-time-setup)
2. [UV — Installing packages](#2-uv--installing-packages)
3. [Ruff — Catching mistakes and formatting code](#3-ruff--catching-mistakes-and-formatting-code)
4. [Pytest — Running tests](#4-pytest--running-tests)
5. [Pre-commit — Automatic checks before every commit](#5-pre-commit--automatic-checks-before-every-commit)
6. [Makefile — Shortcut commands](#6-makefile--shortcut-commands)
7. [Smoke tests — Verifying the live deployment](#7-smoke-tests--verifying-the-live-deployment)
8. [Putting it all together — Daily workflow](#8-putting-it-all-together--daily-workflow)

---

## 1. One-time setup

Before you start, install these two tools on your machine:

| Tool | How to install |
|------|---------------|
| **Python 3.12** | `brew install python@3.12` |
| **UV** | `curl -LsSf https://astral.sh/uv/install.sh \| sh` |

Then run:

```bash
cd lambdas/endpoint_api
make setup
```

This does two things:
1. Creates a virtual environment (`.venv/`) and installs all dependencies
2. Installs pre-commit hooks (explained in [section 5](#5-pre-commit--automatic-checks-before-every-commit))

You only need to do this once. After that, you're ready to code.

---

## 2. UV — Installing packages

### What is it?

UV is a package manager for Python. It replaces `pip` and `requirements.txt` with something faster and more reliable.

The old way you might be used to:
```bash
# Old way (don't do this anymore)
pip install pandas
pip freeze > requirements.txt
```

The problem with the old way is that two people running `pip install pandas` a week apart can get different versions, leading to "works on my machine" bugs.

### How we use it

Dependencies are declared in `pyproject.toml` and pinned in `uv.lock`. Think of `pyproject.toml` as your **shopping list** ("I need pandas") and `uv.lock` as the **receipt** ("I got pandas 2.2.3, which also pulled in numpy 1.26.4"). Everyone who uses the receipt gets the exact same items.

### Example: Adding a new package

Say you need to use the `httpx` library in your code:

```bash
cd lambdas/endpoint_api

# Add it as a production dependency
uv add httpx
```

That's it. UV updates both `pyproject.toml` and `uv.lock` for you. Commit both files.

If you need a package only for development (not deployed to production), add it to the dev group:

```bash
uv add --group dev httpx
```

### When to sync

If you pulled changes from GitHub and someone else added a new package, run:

```bash
make sync
```

This installs exactly what the lock file says, so your local environment matches everyone else's.

---

## 3. Ruff — Catching mistakes and formatting code

### What is it?

Ruff is a tool that does two things:

1. **Linting** — Scans your code for common mistakes, bugs, and bad practices (like using a variable before it's defined, unused imports, or security issues)
2. **Formatting** — Makes your code look consistent (indentation, spacing, quote style) so that everyone's code reads the same way

Without a linter/formatter, every developer writes code in their own style, making it harder to review and maintain. Ruff enforces one style automatically so you don't have to think about it.

### Example: Ruff catching a real issue

Say you wrote this code:

```python
import os
import json

def process_data(messages):
    data = json.loads(messages)
    result = []
    for item in data:
        result.append(item[ "name" ])
    return result
```

Running `make lint && make format` would:

1. **Remove the unused import** (`import os` — you imported it but never used it)
2. **Fix the spacing** inside the brackets (`item[ "name" ]` → `item["name"]`)

Your file gets fixed in place — you just need to save and continue working.

### Commands

```bash
cd lambdas/endpoint_api

# Fix lint issues + format code (use this while developing)
make lint && make format

# Check without changing anything (this is what CI runs)
make check
```

**Tip:** You usually don't need to run these manually. Pre-commit hooks (next section) run them automatically when you commit.

---

## 4. Pytest — Running tests

### What is it?

Pytest is a tool that runs your tests automatically and tells you if something is broken. Instead of manually calling your function in a notebook or script to see if it works, you write a test once and run it every time you make a change.

Each business logic module has a matching test file:

```
bl_conversation_monitoring/  →  tests/test_bl_conversation_monitoring.py
bl_texter_simulator/         →  tests/test_bl_texter_simulator.py
bl_summaries/                →  tests/test_bl_summaries.py
```

### Example: What a test looks like

Here's a real test from our codebase that checks if the conversation monitoring endpoint returns the right response shape:

```python
def test_successful_request_returns_200_with_list_containing_quality_indicators():
    fake_response = [{"0": {"conversation_id": "c1", "quality_indicators": {}}}]

    with patch(
        "bl_conversation_monitoring.main.process_app_request",
        return_value=fake_response,
    ):
        result = bl_cm_main.function_handler(
            app_request={"conversation_id": "c1", "messages": []}
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert isinstance(body, list)
    assert "quality_indicators" in body[0]["0"]
```

What this test does in plain English:
1. Creates a fake response (so we don't call real Databricks)
2. Calls the `function_handler` with a sample request
3. Checks that the status code is 200 and the response has the expected structure

If someone later changes the code and accidentally breaks the response format, this test will catch it before the broken code reaches production.

### Commands

```bash
cd lambdas/endpoint_api

# Run all tests
make test

# Run tests for a specific module
uv run pytest tests/test_bl_conversation_monitoring.py

# Run a single test by name
uv run pytest tests/test_bl_conversation_monitoring.py -k "test_successful_request"
```

When a test fails, pytest shows you what was expected vs. what actually happened:

```
FAILED tests/test_bl_conversation_monitoring.py::test_successful_request_returns_200
  assert result["statusCode"] == 200
  AssertionError: assert 500 == 200
```

This tells you the function returned a 500 error instead of the expected 200. Fix your code and run the test again.

---

## 5. Pre-commit — Automatic checks before every commit

### What is it?

Pre-commit is a tool that runs checks automatically every time you run `git commit`. If any check fails, the commit is blocked until you fix the issue.

This prevents broken or badly formatted code from ever reaching the repository. You don't need to remember to run the linter — it happens for you.

### What happens when you commit

When you run `git commit`, the following checks run automatically on the files you changed:

| Check | What it does |
|-------|-------------|
| **ruff check --fix** | Fixes lint issues (unused imports, etc.) |
| **ruff format** | Formats your code consistently |
| **check-yaml** | Makes sure YAML files are valid |
| **check-json** | Makes sure JSON payload files are valid |
| **detect-private-key** | Blocks you from accidentally committing secrets |
| **no-commit-to-branch** | Prevents committing directly to `main` |

### Example: What happens when a check fails

```bash
$ git add my_file.py
$ git commit -m "add new feature"

ruff-check..............................................................Failed
- hook id: ruff-check
- files were modified by this hook

Fixed 1 error:
  my_file.py: Removed unused import `import os`
```

The hook already fixed the file for you. Just add the fixed file and commit again:

```bash
$ git add my_file.py
$ git commit -m "add new feature"
# All checks pass — commit goes through
```

### Setup

Pre-commit hooks are installed automatically when you run `make setup`. If you skipped that step or need to reinstall:

```bash
cd hermes  # root of the repo, not lambdas/endpoint_api
uv run --project lambdas/endpoint_api pre-commit install
```

---

## 6. Makefile — Shortcut commands

### What is it?

A Makefile is a file that defines shortcut commands so you don't have to remember long or complex commands. Instead of typing `uv run ruff check --fix .`, you just type `make lint`.

### Available commands

Run `make` with no arguments to see all available commands:

```bash
cd lambdas/endpoint_api
make
```

| Command | What it does | When to use it |
|---------|-------------|----------------|
| `make setup` | Installs everything from scratch | First time, or after a clean |
| `make sync` | Re-installs deps from the lock file | After pulling changes from GitHub |
| `make lint` | Finds and auto-fixes code issues | While developing |
| `make format` | Auto-formats your code | While developing |
| `make test` | Runs all tests | Before pushing your branch |
| `make check` | Lint + format check + tests (no auto-fix) | Final validation before pushing (mirrors CI) |
| `make clean` | Removes `.venv`, caches, temp files | When something is broken and you want a fresh start |

### Example: Starting fresh after something breaks

If your virtual environment gets corrupted or you're seeing weird errors:

```bash
cd lambdas/endpoint_api
make clean    # removes .venv and caches
make setup    # reinstalls everything from scratch
make check    # verify everything works
```

---

## 7. Smoke tests — Verifying the live deployment

### What is it?

Smoke tests run **automatically after every deployment** in CI. They send real HTTP requests to the deployed Lambda and verify that it responds correctly. You don't run these locally — they run in GitHub Actions.

Think of it like this: unit tests (pytest) check that your code logic is correct in isolation. Smoke tests check that the deployed Lambda actually works end-to-end in the real environment.

### How it works

1. A config file (`smoke_tests/smoke_test_config.yml`) defines what to test
2. Payload files in `smoke_tests/payloads/` contain sample request bodies
3. After deployment, CI sends each payload to the live Lambda and checks the response

### Example: Adding a smoke test for a new endpoint

If you add a new endpoint `/api/v1/my_model`, create a payload file and add a config entry:

**1. Create `smoke_tests/payloads/my_model.json`:**
```json
{
  "conversation_id": "smoke-test-__RUN_ID__",
  "messages": [{"role": "helper", "message": "hello"}]
}
```

(`__RUN_ID__` gets replaced with the GitHub Actions run ID so each test run is traceable.)

**2. Add an entry in `smoke_tests/smoke_test_config.yml`:**
```yaml
my_model:
  path: /api/v1/my_model
  payload_file: my_model.json
  timeout_seconds: 120
  validation:
    status_code: 200
    body_type: json_object
```

Commit and push — the smoke tests will include your new endpoint on the next deployment. No workflow changes needed.

---

## 8. Putting it all together — Daily workflow

Here's what a typical day looks like:

### Starting work

```bash
cd lambdas/endpoint_api

# If you pulled changes from GitHub, sync your environment
make sync
```

### While coding

Write your code normally. When you're ready to check your work:

```bash
# Auto-fix lint issues and format your code
make lint && make format

# Run tests to make sure nothing is broken
make test
```

### Before pushing

```bash
# Run the full CI check locally (catches issues before CI does)
make check
```

### Committing and pushing

```bash
git checkout -b my-feature-branch      # create a new branch
git add my_changed_files.py             # stage your changes
git commit -m "add new feature"         # pre-commit hooks run automatically
git push -u origin my-feature-branch    # push and open a PR
```

If pre-commit hooks modify any files, just `git add` the modified files and commit again.

### After your PR is merged

CI automatically deploys to ctl-dev and runs smoke tests. Production deployment requires manual approval in GitHub.

---

## Quick reference card

| I want to... | Command |
|--------------|---------|
| Set up my environment | `make setup` |
| Install a new package | `uv add <package>` |
| Sync after pulling changes | `make sync` |
| Fix lint + formatting | `make lint && make format` |
| Run tests | `make test` |
| Validate before pushing | `make check` |
| Start over from scratch | `make clean && make setup` |
