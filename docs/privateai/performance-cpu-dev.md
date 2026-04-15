# Private AI — Request Dispatch, Batching, and Benchmarks

**Last updated:** 2026-04-14  
**Related:** [architecture-cpu-dev.md](architecture-cpu-dev.md)

---

## Overview

Private AI is a black box that processes one HTTP request at a time, per container node. It doesn't matter how fast your Spark cluster is — if only one node is receiving requests, only one request is being processed at any moment, and everything else queues behind it.

The performance lever is **how many requests are in-flight simultaneously**. That is entirely determined by how Spark dispatches work, not by anything inside the API call itself.

---

## How Spark Distributes Work to Private AI

### Start With the Problem

When Spark reads a Delta table, it typically lands the data in a **single partition**. The scrubber UDF runs on that one partition — on one executor — and sends all API calls **sequentially**:

```
Executor 1: call 1 → wait 33s → call 2 → wait 33s → ... → call 21 → done
Wall time: 21 × 33s ≈ 710s
```

All 6 EC2 nodes sit idle while Executor 1 works through its queue one request at a time. This is the baseline (Test 2, 710.3s).

### The Fix: Make Spark the Dispatcher

`repartition(N)` splits the DataFrame into N independent chunks. Each chunk runs on a **separate executor**, and each executor fires its own API call. The NLB distributes those concurrent calls across the EC2 fleet:

```mermaid
flowchart LR
    subgraph spark["Spark Cluster"]
        DF["DataFrame\nN rows\n(1 natural partition)"]
        RP["repartition\nceil(N ÷ batch_size)"]
        subgraph execs["Executors — run in parallel"]
            E1["Partition 1\n≤ batch_size rows\n1 API call"]
            E2["Partition 2\n≤ batch_size rows\n1 API call"]
            E3["Partition 3\n≤ batch_size rows\n1 API call"]
            EN["Partition K\n≤ batch_size rows\n1 API call"]
        end
    end

    NLB["NLB\nround-robin"]

    subgraph ec2["EC2 Fleet — 6× m7i.xlarge"]
        N1["node-a"]
        N2["node-b"]
        N3["node-c"]
        N4["node-d"]
        N5["node-e"]
        N6["node-f"]
    end

    DF --> RP
    RP --> E1 & E2 & E3 & EN
    E1 & E2 & E3 & EN -->|"POST /process/text\n(batch payload)"| NLB
    NLB --> N1 & N2 & N3 & N4 & N5 & N6
```

Now, instead of 21 sequential calls on one executor, you have 21 parallel calls spread across executors — and the NLB routes them across all 6 EC2 nodes. Wall time drops from 710s to the time it takes to complete the last round.

### The Rule: 1 Partition Must Equal 1 API Call

The UDF's internal loop chunks a partition's rows into batches of `batch_size` and fires one request per chunk. If a partition holds more rows than `batch_size`, the loop fires **two requests sequentially** — which defeats the whole point of repartitioning.

The formula that guarantees exactly one API call per partition is **ceiling division**:

```
num_partitions = math.ceil(row_count / batch_size)
```

**Why not floor (`//`)?** Floor division looks almost right but silently breaks things:

```
floor(2073 / 100) = 20 partitions → 103 rows each → 2 API calls per partition → 40 total calls
ceil(2073 / 100)  = 21 partitions → 98–99 rows each → 1 API call per partition → 21 total calls
```

With floor, you doubled total API calls while only doubling concurrency — the gains cancel out. This is exactly what happened in Test 3a (661s), which used floor division and produced no meaningful improvement over the baseline despite correct repartitioning.

### How Wall Time is Calculated

Once the partition count and node count are set, wall time follows from a simple model:

```
rounds    = ceil(total_API_calls / EC2_nodes)
wall_time ≈ rounds × avg_request_latency
```

Example: 21 partitions, 6 EC2 nodes, ~33s avg latency:

```
ceil(21 / 6) = 4 rounds × 33s ≈ 132s
```

Real-world times are higher due to request latency variance (30s–200s per call depending on text complexity), Spark stage overhead, and cluster warm-up. But the model is accurate directionally — halving rounds halves wall time.

### Partition Count Rule by Table Size

| Rows | `batch_size=100` | `batch_size=200` | Notes |
|---|---|---|---|
| 2,073 | 21 partitions | 11 partitions | Benchmark table size |
| 10,000 | 100 partitions | 50 partitions | |
| 50,000 | 500 partitions | 250 partitions | |
| 105,009 | 1,051 partitions | 526 partitions | `good_egg` table |

For tables with ~1,200 rows/partition as a baseline configuration (as used across other Alchemy tables), the effective batch size aligns naturally with the production `batch_size=100` setting.

---

## ECS Fargate Benchmarks (March 2026)

All tests run on `ctl-external-contractors`, `i3en.xlarge` Spark single-node cluster, 2,073 rows from `escalation.additional_information`.

### Full Benchmark History

| Test | ECS Tasks | `batch_size` | Partitions | Total API Calls | Wall Time | vs Baseline |
|---|---|---|---|---|---|---|
| **2** — no repartition, baseline | 2 | 100 | 1 | 21 (sequential) | **710.3s** | — |
| **3a** — floor division repartition | 2 | 100 | 20 | 40 (2 per partition) | **661.1s** | −7% |
| **6** — ThreadPoolExecutor inside UDF | 2 | 100 | 1 | 21 (2 threads) | **652.4s** | −8% |
| **3b** — ceil repartition | 2 | 100 | 21 | 21 (1 per partition) | **606.3s** | −15% |
| **3c** — ceil repartition, 4 tasks | 4 | 100 | 21 | 21 | **363.0s** | −49% |
| **3d** — ceil repartition, larger batch | 4 | 200 | 11 | 11 | **320.0s** | −55% |

**Key findings:**

- **Test 3a vs 3b:** Floor vs ceiling division. Same partition count (20 vs 21), but floor produced 40 API calls vs 21. Halving API calls with `ceil` saved ~55s even on a 2-task service.
- **Test 3b vs 3c:** Adding 2 more ECS tasks (2 → 4) reduced wall time by 243s — a bigger gain than all code changes combined.
- **Test 6:** `ThreadPoolExecutor` inside the UDF adds code complexity without meaningful benefit. The bottleneck is backend request latency, not Python dispatch overhead. Repartition is simpler and more effective.

### Why ThreadPoolExecutor Is Not the Answer

```
Test 6: 21 batches / 2 workers = 11 rounds
If avg latency were ~33.8s: 11 × 33.8 ≈ 372s  (theoretical)
Actual:                                   652.4s (actual)
```

During Test 6, ALB target response time was 50–110s average with a spike to 239s. The thread pool exposed the variability — one slow request blocked all threads behind it. Repartition distributes this variance across independent Spark tasks, which naturally rebalance via Spark's scheduler.

---

## EC2 Benchmark (April 2026)

After DNS cutover (hermes#676), Test 3 configuration was re-run against the new EC2-backed NLB.

| Component | Value |
|---|---|
| Infrastructure | 2× EC2 `m7i.xlarge` behind NLB |
| Rows | 2,073 |
| `batch_size` | 100 |
| Partitions | 21 |
| Wall time | **218.4s (3.6 min)** |

### EC2 vs ECS Fargate — Apples-to-Apples Comparison

| Configuration | Infra | Nodes/Tasks | `batch_size` | Wall Time | vs EC2 |
|---|---|---|---|---|---|
| EC2 Test 3 | EC2 m7i.xlarge | **2** | 100 | **218.4s** | — |
| ECS Test 3c | ECS Fargate | 4 | 100 | 363.0s | +66% slower |
| ECS Test 3d | ECS Fargate | 4 | 200 | 320.0s | +47% slower |
| ECS Test 3b | ECS Fargate | 2 | 100 | 606.3s | +178% slower |

**2 EC2 nodes outperformed 4 Fargate tasks** running the same test configuration. The gain is entirely from CPU microarchitecture — not instance count.

---

## Why EC2 `m7i.xlarge` Beats Fargate

Private AI uses transformer-based NLP inference at request time. The dominant compute operation is matrix multiplication across token embeddings. Modern CPUs accelerate this through specialised SIMD/AMX instruction paths that NLP inference runtimes (PyTorch, ONNX Runtime, OpenVINO) use automatically.

### Instruction Path Impact

| Instruction Set | Width | Speedup vs Scalar |
|---|---|---|
| SSE4.2 | 128-bit | ~3–4x |
| AVX2 | 256-bit | ~6–8x |
| AVX-512 VNNI | 512-bit | ~10–14x |
| **AMX** (Advanced Matrix Extensions) | 2D tile matrix unit | **~30–40x** |

The `m7i` family is powered by **Intel Xeon Scalable Sapphire Rapids** — the first AWS general-purpose instance family with AMX support. Private AI explicitly optimises for AMX.

### Why Fargate Cannot Use AMX

Fargate is serverless: AWS assigns your container to an arbitrary host in its Fargate fleet. You cannot pin CPU microarchitecture. Tasks may land on different CPU generations across restarts and scaling events. Even on newer Fargate hosts, there is no in-container guarantee that AMX is active.

> From the Private AI vendor docs:  
> *"Private AI's optimized CPU inference uses hand-coded AMX and AVX-512 VNNI instructions. Newer CPU architectures provide 3x or more performance improvement over previous generations. Avoid AWS Fargate (older CPU architectures)."*

### Cost vs Throughput

| Option | vCPU | AMX | Throughput | Monthly (2 instances) |
|---|---|---|---|---|
| Fargate 4096 | 4, generation unknown | ❌ | ~300–600 words/sec | ~$290 |
| Fargate 16384 | 16, generation unknown | ❌ | ~1,200–1,800 words/sec | ~$1,150 |
| **EC2 `m7i.xlarge`** | **4, Sapphire Rapids** | **✅** | **~834 words/sec** | **~$200** |

EC2 `m7i.xlarge` matches the throughput of Fargate 16384 at one-sixth the cost.

---

## Vendor Throughput Benchmarks (`HIGH_AUTOMATIC` accuracy)

| Instance | vCPU | words/sec | words/sec per vCPU |
|---|---|---|---|
| `m7i.xlarge` | 4 | 834 | 208 |
| `m7i.2xlarge` | 8 | ~1,400 (est.) | ~175 |
| `m7i.4xlarge` | 16 | 1,843 | 115 |

4× the vCPU → only **2.2×** the throughput. The per-vCPU efficiency drops sharply as instance size grows. This is the core argument for **horizontal scaling over vertical scaling**.

---

## Horizontal Scaling: Nodes vs CPU

### The Key Insight

Private AI processes **one request at a time per container** (vendor recommendation for CPU deployments). Each node is an independent concurrent request handler. Adding nodes scales throughput **near-linearly**. Upsizing a node's vCPU scales throughput **sub-linearly**.

### Projected Throughput by Fleet Configuration

| Configuration | Nodes | Total vCPU | Est. words/sec | Cost/hr |
|---|---|---|---|---|
| Original (pre-PR) | 2× m7i.xlarge | 8 | ~1,668 | ~$0.40 |
| 3× m7i.xlarge | 3 | 12 | ~2,502 | ~$0.60 |
| 2× m7i.4xlarge (vertical) | 2 | 32 | ~3,686 | ~$1.61 |
| **6× m7i.xlarge (this PR)** | **6** | **24** | **~5,004** | **~$1.21** |
| 8× m7i.xlarge | 8 | 32 | ~6,672 | ~$1.61 |

**6× m7i.xlarge delivers ~5,004 words/sec at $1.21/hr.** The vertical equivalent (2× m7i.4xlarge, same vCPU count) gives ~3,686 words/sec at $1.61/hr — 36% less throughput at 33% higher cost.

### Wall Time Projections at 6 Nodes (Theoretical)

Using `batch_size=100`, `ceil(rows / 100)` partitions, avg request latency ~33s:

```
wall_time ≈ ceil(partitions / 6) × 33s
```

| Table Size | Partitions | Rounds (6 nodes) | Estimated Wall Time |
|---|---|---|---|
| 2,073 rows | 21 | 4 | ~132s |
| 10,000 rows | 100 | 17 | ~561s |
| 50,000 rows | 500 | 84 | ~46 min |
| 105,009 rows | 1,051 | 176 | ~97 min |

> **Note:** Request latency is highly variable (30s–200s) depending on text complexity. These projections assume average latency. The `good_egg` table (105,009 rows) also requires `num_partitions` tuning — the pre-scaling setting of 40 was under-partitioned; ~1,050 is the correct target for `batch_size=100`.

---

## Load Distribution Validation

**Test run `b1ecad27` (2026-04-14, post-DNS cutover)**  
Table: `good_egg`, 105,009 rows, `num_partitions=40`, `batch_size=100`

| Node | NetworkIn (peak) | NetworkIn (~total, 16 min) |
|---|---|---|
| node-a | 439 KB/min | ~5.4 MB |
| node-b | 373 KB/min | ~4.8 MB |

**~53/47 split** — NLB round-robin confirmed working. Both nodes received real traffic rather than one node hot-spotting.

Note: `num_partitions=40` was below optimal for 105,009 rows. Throughput was estimated at ~6.5 rows/sec, constrained by the low partition count limiting concurrent API streams to 40 rather than the ~1,050 the table warrants.

**Test 3 load distribution (2026-04-01, 2 nodes)**

| Signal | node-a | node-b |
|---|---|---|
| CPU peak | ~98.3% at 11:38Z | ~99.9% at 11:33Z |
| NetworkIn peak | 647,262 B/min | 438,565 B/min |
| NetworkIn total | 1,761,196 B (51.9%) | 1,629,720 B (48.1%) |
| NetworkOut total | 2,290,894 B (45.4%) | 2,755,219 B (54.6%) |

Both nodes were heavily utilised, with overall traffic share close to an even split. The observed imbalance is consistent with long-running requests completing at different times — not with broken load balancing.

---

## Summary of Tuning Rules

| Rule | Why |
|---|---|
| `num_partitions = ceil(rows / batch_size)` | Guarantees 1 API call per partition, maximises NLB-level concurrency |
| `batch_size = 100` | Validated safe at m7i.xlarge throughput; larger batches reduce round count but see diminishing returns beyond ~200 |
| Scale nodes, not vCPU | Per-vCPU throughput drops steeply; per-node throughput scales linearly |
| Match Spark executors to EC2 node count | Extra executors queue behind busy nodes; too few executors leave nodes idle |
| Check `CPUUtilization` before adding nodes | CPU must be confirmed saturated (80–99% sustained) before adding capacity is justified |
