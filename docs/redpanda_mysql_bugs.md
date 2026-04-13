# Redpanda Connect `mysql_cdc` — Snapshot Bugs

**Codebase**: `/Users/mchen/connect/internal/impl/mysql/`
**Observed on**: `message` VRD pipeline (`d7cl7rnkj58c73eg3h6g`)

---

## Conclusion

Three bugs interact to create an **infinite, self-resetting snapshot loop** that can never make forward progress:

- **Bug 1** — Snapshot loops forever on composite PK tables (wrong cursor values due to Go map randomness).
- **Bug 2** — Checkpoint is never written when snapshot completes, so every restart re-runs the full snapshot from scratch.
- **Bug 3** — IAM token (15 min) expires during long snapshots. Canal fails to authenticate when starting CDC, triggering a restart — which Bug 2 ensures becomes a full re-snapshot.

Bugs 2 and 3 compound each other: Bug 3 forces restarts, Bug 2 ensures each restart redoes the entire snapshot. On the `message` pipeline this produces a ~1h50min cycle that repeats indefinitely, causing S3 to accumulate unbounded duplicate data.

**Real observation — `message` table:**

| Location | Row Count |
|----------|-----------|
| MySQL source | 391,981,558 |
| S3 (observed) | 1,032,975,275 (~2.6× source) |

All S3 rows have `operation = "read"` — no real CDC events have ever been written.

---

## Bug 1 — Composite PK Cursor: Map Iteration Order is Random

**File**: `snapshot.go:197–209`
**Affects**: Tables with composite primary keys (e.g., `survey_value (survey_id, question_id)`)

### Root Cause

Snapshot uses cursor-based pagination. After each batch the last-seen PK values are stored in a `map[string]any`. The next batch is fetched with a `WHERE (col_a, col_b) > (?, ?)` clause. Column order in the WHERE clause is deterministic, but **placeholder values come from map iteration — which is random in Go**.

```go
// snapshot.go:199
var lastSeenPkVals []any
for _, pkCol := range *lastSeenPkVal {   // ← Go map iteration is RANDOM
    lastSeenPkVals = append(lastSeenPkVals, pkCol)
}
// Column order is fixed:   WHERE (survey_id, question_id) > (?, ?)
// But values may be wrong: values = [7, 42] instead of [42, 7]
```

Wrong cursor → MySQL returns rows from an earlier position → same rows re-read indefinitely. The snapshot never completes for that table.

### Fix

Replace map iteration with ordered iteration using the `pk []string` slice:

```go
for _, col := range pk {
    lastSeenPkVals = append(lastSeenPkVals, (*lastSeenPkVal)[col])
    placeholders = append(placeholders, "?")
}
```

---

## Bug 2 — Checkpoint Never Written After Snapshot Completes

**File**: `input_mysql_stream.go:521–527, 762–767`
**Affects**: All tables

### Root Cause

Every snapshot row is emitted with `Position: nil`. When S3 acknowledges a batch, `ackFn` silently skips writing a checkpoint for nil positions:

```go
// input_mysql_stream.go:762-767
offset := *maxOffset
if offset == nil {
    return nil   // snapshot message: no checkpoint written
}
return i.setCachedBinlogPosition(ctx, *offset)   // only reached by CDC events
```

A checkpoint is only written when the first CDC event is acknowledged. If the pipeline restarts before any CDC event arrives:

```go
// input_mysql_stream.go:386
pos, _ := i.getCachedBinlogPosition(ctx)   // nil — no checkpoint on disk
if i.streamSnapshot && pos == nil {
    snapshot = NewSnapshot(...)              // full re-snapshot triggered
}
```

**Real observation**: `operation = "read"` count of **1785** in S3 — the snapshot ran 1,785 times before any checkpoint was ever written.

### Fix

Write the checkpoint immediately after snapshot completes, before starting canal:

```go
// In startMySQLSync(), after snapshot.releaseSnapshot(ctx):
if err = i.setCachedBinlogPosition(ctx, *startPos); err != nil {
    return fmt.Errorf("writing post-snapshot checkpoint: %w", err)
}
```

---

## Bug 3 — IAM Token Expires During Long Snapshot

**File**: `input_mysql_stream.go:335–449`
**Affects**: Pipelines where snapshot duration > 15 min (IAM token validity)

### Root Cause

`Connect()` generates a fresh IAM token and bakes it into the canal config. Canal does **not** connect to MySQL at this point — it only connects when `canal.RunFrom()` is called after the snapshot completes.

```go
func (i *mysqlStreamInput) Connect(ctx context.Context) error {
    i.iamAuthTokenBuilder(ctx)                     // token generated (15 min validity)
    canalConfig.Password = i.mysqlConfig.Passwd    // baked into canal config
    canal.NewCanal(canalConfig)                    // NOT connected yet

    go func() { i.startMySQLSync(ctx, pos, snapshot) }()
}

func (i *mysqlStreamInput) startMySQLSync(...) {
    snapshot.readSnapshot(ctx)   // may take 110+ min (separate sql.Open connection)
    i.canal.RunFrom(*pos)        // canal connects NOW — token expired long ago → ERROR 1045
}
```

### Why `message` snapshot takes 110 min (not 30)

- Encrypted rows are large (~2–5 KB each)
- 50,000 rows/batch × ~2 KB = ~100 MB per S3 multipart upload
- Large uploads time out → `auto_replay_nacks` retries → fills `checkpoint_limit` (75,000)
- `Track()` blocks → `readMessages` blocks → snapshot stalls

### Cascade

```
T+0      IAM token generated (expires T+15min)
         Snapshot starts

T+15min  Token expires — canal hasn't connected yet

T+110min Snapshot completes
         canal.RunFrom() → ERROR 1045 (token expired 95 min ago)
         Retries 3× → all fail

         Connect() called again
         getCachedBinlogPosition() → nil  (Bug 2)
         New snapshot starts → CYCLE REPEATS ♻️
```

Each cycle is consistently ~1h50min. Binlog positions in the logs confirm real restarts:

```
Cycle 1: 09:30:46  ERROR 1045  binlog pos 1,112,153
Cycle 2: 11:20:38  ERROR 1045  binlog pos 2,848,538  (+1h50min)
Cycle 3: 13:10:44  ERROR 1045  binlog pos 4,561,498  (+1h50min)
Cycle 4: 15:01:23  ERROR 1045  binlog pos 6,279,235  (+1h50min)
```

### Immediate Fix

Manually write a checkpoint to skip the snapshot:

```bash
echo -n "mysql-bin-changelog.000925:6279235" | \
  aws s3 cp - s3://hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw/ctl-dev/platformdb-test/vrd/message/checkpoint/checkpoint.json
```

### Long-term Fixes

**Config** — reduce batch size to keep S3 uploads fast:
```hcl
redpanda_s3_batching_count       = 5000   # was 50000
redpanda_snapshot_max_batch_size = 5000   # was 50000
```

**Code** — refresh IAM token just before `canal.RunFrom()`:
```go
if i.iamAuthEnabled && i.iamAuthTokenBuilder != nil {
    if err := i.iamAuthTokenBuilder(ctx); err != nil {
        return fmt.Errorf("refreshing IAM token before CDC: %w", err)
    }
    i.canal.SetPassword(i.mysqlConfig.Passwd)
}
i.canal.RunFrom(*pos)
```

---

## Summary

| # | Bug | Affected | Symptom | Fix |
|---|-----|----------|---------|-----|
| 1 | Composite PK cursor values in wrong order | Composite PK tables | Snapshot loops forever on that table | Fix map iteration order in `snapshot.go` |
| 2 | Checkpoint never written after snapshot | All tables | Every restart = full re-snapshot | Write checkpoint immediately after snapshot completes |
| 3 | IAM token expires before snapshot finishes | Large tables (e.g., `message`) | ~1h50min restart cycles; ERROR 1045 | Refresh token before `canal.RunFrom()`; reduce batch size |

Bugs 2 and 3 interact: Bug 3 triggers restarts, Bug 2 ensures each restart re-runs the full snapshot.
