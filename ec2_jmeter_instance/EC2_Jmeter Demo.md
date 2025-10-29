# JMeter EC2 Instance 


## What is this System?

**EC2 + JMeter CDC Testing System**

This is a cloud-based test environment where we run automated database operations to test Change Data Capture (CDC) functionality.

**What it is:**
- An **EC2 compute instance** (running **Amazon Linux 2023**) with JMeter installed that continuously executes database operations (**inserts and updates**) against an **Aurora PostgreSQL database** (version 16.6)
- The **Aurora PostgreSQL database** runs in the background with logical replication enabled for Change Data Capture
- The **JMX file** defines the test pattern: 6 operations per cycle (3 INSERTs + 3 UPDATEs) across three tables: `callers`, `counselors`, and `queue_entries`

**Why we built it:**
We needed a way to generate realistic, continuous database activity to test whether tools (like Estuary) can accurately capture and replicate all the information received.

**What it enables:**
- **Validate CDC pipelines**: Ensure replication tools capture every database change without data loss
- **Test at scale**: Run thousands or millions of operations to stress-test the replication system
- **Controlled testing**: Generate predictable patterns of data changes on-demand
- **Safe experimentation**: Test failure scenarios, configuration changes, or new tools without risk to production

Essentially, it's a "data change generator" that lets us prove CDC systems work correctly before deploying them to production.

---

## Prerequisites

- SSH key file: `hermes-jmeter-richard.pem`
- EC2 instance IP: `3.236.201.253`
- AWS account: data-sandbox (851725615284)

## Quick Start Guide

**Run Single JMeter Instance:**
```bash
# 1. Connect to EC2
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253

# 2. Start JMeter test (runs in background)
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "cd ~/jmeter-tests && jmeter -n -t 'DMS CDC Poc Postgres Sandbox.jmx' -l results.jtl -j jmeter.log"

# 3. View test results
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "tail -n 10 ~/jmeter-tests/results.jtl"

# 4. Check database row counts
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "PGPASSWORD='EbOfZQ1jzInxe6DviphF' psql -h aurora-synth-pg.cluster-cpg2y6wyivzu.us-east-1.rds.amazonaws.com -U app_user -d postgres -c 'SELECT '\''callers'\'' as table_name, COUNT(*) as row_count FROM callers UNION ALL SELECT '\''counselors'\'', COUNT(*) FROM counselors UNION ALL SELECT '\''queue_entries'\'', COUNT(*) FROM queue_entries ORDER BY table_name;'"

# 5. Stop JMeter
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "pkill -f 'jmeter.*DMS CDC'"
```

**Run Multiple JMeter Instances (30):**
```bash
# Start 30 instances
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "cd ~/jmeter-tests && for i in {1..30}; do nohup jmeter -n -t 'DMS CDC Poc Postgres Sandbox.jmx' -l results_\$i.jtl -j jmeter_\$i.log > /dev/null 2>&1 & done && echo '30 instances started'"

# Check number of running instances
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "pgrep -f 'ApacheJMeter.jar' | wc -l"

# Stop all instances
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 "pkill -9 java"
```

**Check Database Row Counts:**
```bash
ssh -i ~/.ssh/hermes-jmeter-richard.pem ec2-user@3.236.201.253 'PGPASSWORD="EbOfZQ1jzInxe6DviphF" psql -h aurora-synth-pg.cluster-cpg2y6wyivzu.us-east-1.rds.amazonaws.com -U app_user -d postgres -c "SELECT '\''callers'\'' as table_name, COUNT(*) as row_count FROM callers UNION ALL SELECT '\''counselors'\'', COUNT(*) FROM counselors UNION ALL SELECT '\''queue_entries'\'', COUNT(*) FROM queue_entries ORDER BY table_name;"'
```