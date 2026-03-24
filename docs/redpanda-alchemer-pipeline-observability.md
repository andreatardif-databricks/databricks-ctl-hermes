# Redpanda Alchemer Pipeline Observability

**Ticket:** DATA-1909 | **Pipeline:** `hermes-preprod-us-east-1-ctl-dev-alchemer-pipeline`

## Approach

Redpanda Cloud does not support the native `metrics:` backend available in self-hosted Redpanda Connect. Instead, observability is implemented via HTTP processor branches embedded in the pipeline YAML that call the Datadog API directly. All calls are fire-and-forget — 5s timeout, 0 retries, errors logged as warnings so they never fail a pipeline run.

## Signals

### Events (`POST /api/v1/events`)
| Title | Type | When |
|---|---|---|
| Alchemer Pipeline Started | `info` | Start of every run |
| Alchemer Pipeline Survey Error | `error` | Per survey with failures |
| Alchemer Pipeline Complete | `success` | End of every successful run |

### Metrics (`POST /api/v2/series`)
| Metric | Type | Tags |
|---|---|---|
| `redpanda.alchemer.surveys_discovered` | gauge | `env`, `pipeline` |
| `redpanda.alchemer.files_written` | count | `env`, `pipeline`, `table`, `survey_id` |
| `redpanda.alchemer.survey_processed` | count | `env`, `pipeline`, `status:success\|error`, `survey_id` |

## Monitors (Terraform)

Three monitors in `terraform/datadog/main.tf`:

| Monitor | Condition |
|---|---|
| Survey fetch/write errors | `survey_processed{status:error} > 0` in last 24h |
| Pipeline did not complete (26h) | No "Pipeline Complete" event in 26h window |
| No files written to S3 | `files_written == 0` in last 24h |

The 26h window gives a 2h buffer above the expected daily run cadence.

## Limitations

- **No native cloud metrics** — Redpanda Cloud does not expose CPU, memory, or throughput to external backends.
- **Crash detection is delayed** — the no-completion monitor only fires after the 26h window passes, not in real time.
- **Metric cardinality** — `survey_id` tag increases timeseries count; ~200 surveys x 3 tables = ~600 custom metric timeseries.
- **`DATADOG_API_KEY` must be scoped** — `metrics_write` + `events_write` only, no read access needed.

## Cost

- ~800 Datadog API calls/night at 200 surveys — negligible egress
- ~600 custom metric timeseries at standard Datadog pricing
- Events and monitors are included in all Datadog tiers

## Setup

1. **Redpanda Cloud** -> pipeline -> Secrets -> add `DATADOG_API_KEY`
2. **Redpanda Cloud** -> pipeline -> Configuration -> paste `alchemy/redpanda/pipelines/alchemer_pipeline.yaml`
3. Trigger a run -> verify events in Datadog Events Explorer and metrics in Metrics Explorer
4. Apply Terraform monitors:
   ```bash
   cd hermes/terraform/datadog && terraform plan && terraform apply
   ```
5. Update monitor notification targets (`@slack-data-alerts`) to match your team's Slack channel
