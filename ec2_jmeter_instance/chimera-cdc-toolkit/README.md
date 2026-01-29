# Chimera CDC Demo Toolkit

Scripts to run the CDC dry run demo from your laptop.

## Prerequisites

- AWS CLI configured with `data-sandbox` and `preprod` profiles
- `jq` installed (`brew install jq`)

## Quick Start

```bash
# Make scripts executable
chmod +x *.sh

# Start normal test (inserts every 60 seconds)
./start-psql-test.sh

# Check status and row counts
./check-status.sh

# Stop the test
./stop-psql-test.sh

# Start FAST test (inserts every 5 seconds) - for demo impact
./start-psql-test-fast.sh
```

## What the Test Does

Each iteration inserts data in 3 tables using psql:

| Table | Inserts per cycle |
|-------|------------------|
| follow_up_prompts | 3 rows |
| follow_ups | 3 rows |
| follow_up_attempts | 3 rows |

All records use `affiliate_id = 'dedryrun'` for easy filtering.

## Demo Flow

1. **Start slow test** to show data trickling in:
   ```bash
   ./start-psql-test.sh
   ```

2. **Monitor progress** (run multiple times):
   ```bash
   ./check-status.sh
   ```

3. **Show Redpanda** - CDC events flowing through

4. **Show Databricks** - data landing in tables

5. **Switch to FAST mode** to show throughput:
   ```bash
   ./stop-psql-test.sh
   ./start-psql-test-fast.sh
   ```

6. **Watch the burst in real-time**:
   ```bash
   ./watch-counts.sh
   ```

7. **Stop when done**:
   ```bash
   ./stop-psql-test.sh
   ```

## Scripts Reference

| Script | Description |
|--------|-------------|
| `start-psql-test.sh` | Start CDC inserts (default 60s interval) |
| `start-psql-test.sh 30` | Start with custom interval (30 seconds) |
| `start-psql-test-fast.sh` | Start with 5s interval for high throughput |
| `stop-psql-test.sh` | Stop the CDC test |
| `check-status.sh` | Check process status and row counts |
| `watch-counts.sh` | Continuously watch row counts (Ctrl+C to stop) |

## Instance Details

| Item | Value |
|------|-------|
| Instance ID | `i-0f3beb29057d0ed44` |
| Database | `shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com` |
| DB Name | `chimera_backend` |
| DB User | `synthetic_data_eng_rw` |

## Troubleshooting

**Scripts fail with "command not found":**
```bash
chmod +x *.sh
```

**AWS credentials expired:**
```bash
aws-sso login --sso central-sso
```

**No data in database:**
- Check test is running: `./check-status.sh`
- Look for errors in the log output

**Password fetch fails:**
- Make sure you're logged into both `data-sandbox` and `preprod` profiles
- The DB password is stored in preprod Secrets Manager
