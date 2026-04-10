# Redpanda Platform DB Pipeline Grouping Strategy: VRD vs Non-VRD

**Date:** 2026-04-10
**Author:** Data Engineering
**Status:** Proposed

---

## Classification: VRD vs Non-VRD (replaces Tier 1 / Tier 2)

In Hermes, the previous Tier 1 / Tier 2 table classification is retired. All Platform DB tables are now classified as either **VRD** or **Non-VRD**. There are no tiers.

The practical rule for promotion: **any table that requires Private AI scrubbing must be in VRD**. If a table currently sitting in the non-VRD pipeline is identified as needing Private AI scrubbing, it is promoted to VRD — given its own dedicated pipeline with an independent binlog checkpoint. This ensures that scrubbing workflows can operate on a per-table basis without being coupled to the lifecycle of all other non-VRD tables.

---

## Background

### Why We Need a Grouping Strategy

The Platform DB CDC pipeline uses Redpanda `mysql_cdc` to stream MySQL binlog changes to S3. As we scale to cover all Platform DB tables, two key limitations of Redpanda's `mysql_cdc` dictate how we must architect our pipelines:

**Limitation 1 — No single-table reload**
`mysql_cdc` maintains a single binlog checkpoint per pipeline. All tables within one pipeline share the same binlog position stored in S3. If any table in a multi-table pipeline requires a reload or resync, the entire pipeline must be dropped and recreated — triggering a full re-snapshot of every table in that pipeline from scratch. There is no mechanism to resync just one table independently.

**Limitation 2 — Adding a new table triggers full re-snapshot**
If a new table is added to an existing multi-table pipeline, `mysql_cdc` must re-snapshot all tables in that pipeline to maintain binlog consistency. The only alternative (`stream_snapshot: false`) skips historical data for the new table entirely — meaning no backfill.

These two constraints have a direct implication: **every table grouped into the same pipeline will always be managed as a single unit**. If one table has an issue, all tables in the group are affected.

### Precedent: DMS Wakanda

In the existing DMS Wakanda pipeline, all Tier 2 Platform DB tables are already processed in a single job. This confirms that non-critical, lower-volume tables can share a processing unit without significant operational risk — as long as individual-table resync is not a hard requirement.

The same philosophy applies here: tables that do not require independent lifecycle management can safely share a pipeline.

---

## Grouping Strategy: VRD vs Non-VRD

We split all Platform DB tables into two groups based on their VRD classification.

### What is VRD?

VRD (Verbatim Recorded Data) tables contain sensitive or high-value data that requires:
- **Independent resync capability** — if data is corrupted or a snapshot fails, only that table should need to be reloaded, not all Platform DB tables.
- **Dedicated monitoring** — each table has sufficient volume and business criticality to warrant its own pipeline health signal.
- **Isolation** — downstream consumers rely on these tables being available and current independently of any other table's state.

### VRD Tables — One Pipeline Per Table (11 pipelines)

Each VRD table gets a **dedicated pipeline** with its own independent binlog checkpoint. A failure or resync on one VRD table has zero impact on any other table.

| Table | Justification |
|-------|---------------|
| `actor` | Core user entity |
| `conversation` | Core conversation entity |
| `good_egg` | High-value counselor recognition data |
| `message` | Largest table; contains verbatim conversation text |
| `note` | Counselor notes; sensitive PII-adjacent content |
| `reporting_log_value` | Critical reporting metrics |
| `search_term` | High-volume search index data |
| `survey_value` | Survey response values |
| `texter_survey_response_value` | Texter survey verbatim responses |
| `user` | Core user account entity |
| `user_profile_value` | User profile verbatim content |

### Non-VRD Tables — One Shared Pipeline (1 pipeline)

All remaining Platform DB tables share a **single pipeline** with one shared binlog checkpoint. These tables are configuration, operational, or supporting data that:
- Are lower in volume and business criticality
- Do not require independent resync
- Can be treated as a single operational unit (consistent with the DMS Wakanda pattern)

---

## S3 Path Structure

The path structure enforces the VRD/non-VRD boundary and makes it clear where the checkpoint lives for each group.

### VRD Tables

Each VRD table has its own pipeline with its own S3 checkpoint. The checkpoint file lives **alongside the data files** within the table's folder.

```
ctl-dev-cdc/
└── platformdb-test/
    └── vrd/
        ├── actor/
        │   ├── checkpoint.json          ← pipeline checkpoint (binlog position)
        │   └── 2026-04-10T00-00-00.json ← CDC data file
        ├── conversation/
        │   ├── checkpoint.json
        │   └── 2026-04-10T00-00-00.json
        ├── message/
        │   ├── checkpoint.json
        │   └── 2026-04-10T00-00-00.json
        └── ... (one folder per VRD table)
```

Each folder is self-contained: the checkpoint and all data for that table live together. A table reload means dropping and recreating only that pipeline, touching only that folder.

### Non-VRD Tables

All non-VRD tables share a single pipeline with a single checkpoint. The checkpoint lives **at the `non-vrd/` root**, while each table's data files live in a subfolder beneath it.

```
ctl-dev-cdc/
└── platformdb-test/
    └── non-vrd/
        ├── checkpoint.json              ← shared pipeline checkpoint (one binlog position for all non-VRD tables)
        ├── action_item/
        │   └── 2026-04-10T00-00-00.json
        ├── action_item_read_log/
        │   └── 2026-04-10T00-00-00.json
        ├── actor_conversations/
        │   └── 2026-04-10T00-00-00.json
        └── ... (one subfolder per non-VRD table)
```

Because all non-VRD tables share one checkpoint, a reload of any one table requires recreating the entire non-VRD pipeline — all tables will be re-snapshotted together. This is acceptable for non-VRD tables given the DMS Wakanda precedent and their lower individual criticality.

---

## Pipeline Count Summary

| Group | Pipelines | Tables | Checkpoint |
|-------|----------:|-------:|------------|
| VRD | 11 | 11 | Per-table, inside `vrd/{table}/` |
| Non-VRD | 1 | ~122 | Shared, at `non-vrd/` root |
| Synthetic | ~9 | — | Per synthetic table |
| **Total** | **~21** | **~133** | |

This is a significant reduction from the previous approach of one pipeline per table for all tables, and stays well within Redpanda's cluster pipeline quota.

---

## Trade-offs

| | VRD (individual) | Non-VRD (shared) |
|--|-----------------|-----------------|
| Resync granularity | Per table | Entire group |
| Adding a new table | No impact on others | Full re-snapshot of all non-VRD tables |
| Failure blast radius | Single table | All non-VRD tables |
| Pipeline count | 11 | 1 |
| Monitoring granularity | Per table | Per pipeline |
| Acceptable? | Yes — by design | Yes — consistent with DMS Wakanda pattern |

---

## Non-VRD Table List

All tables not listed in the VRD group above. These all share the single `non-vrd` pipeline.

| Table |
|-------|
| action_item |
| action_item_read_log |
| actor_conversations |
| actor_flag |
| actor_name |
| area_codes |
| audit_associations |
| audit_logs |
| auto_message_bot |
| auto_message_bot_conversation |
| auto_message_bot_node |
| auto_message_bot_node_transition |
| auto_message_bot_selection_strategy |
| automated_message_log_entry |
| ban |
| ban_event |
| behavior |
| beta_group |
| beta_member |
| coach_feedback |
| contact_form_response |
| contact_form_submission |
| conversation_feedback |
| conversation_feedback_note_flag |
| conversation_flag |
| conversation_language_state |
| conversation_metadata |
| conversation_notification |
| conversation_participation |
| conversation_queue |
| conversation_request |
| conversation_risk_assessment_log |
| conversation_space |
| conversation_space_sequence |
| conversation_star |
| conversation_state_log |
| conversation_topic |
| delayed_job |
| direct_message |
| doctrine_migration_versions |
| escalation |
| escalation_behavior |
| escalation_skill |
| escalation_type |
| example_good_egg |
| example_response |
| example_response_message_usages |
| example_response_order |
| example_response_tag |
| example_response_tags |
| export_job |
| feedback_comment |
| flag |
| flag_entries |
| form |
| form_option |
| form_question |
| good_egg_type |
| high_impacter_change |
| intrado_authentication |
| keyword |
| level_change |
| login |
| management_plan |
| message_referral_usage |
| message_tag |
| message_triage_response |
| note_actor |
| note_message |
| number_request |
| policy |
| policy_agreement |
| policy_option |
| preference |
| profile |
| profile_field |
| profile_value |
| psap |
| psap_communities |
| psap_community |
| queue_doodles |
| queue_level |
| queue_observation |
| queue_observation_capacity |
| referral |
| referral_contact_detail |
| referral_contact_point |
| referral_taxonomies |
| release_note_step |
| release_notes |
| reporting_log |
| reporting_log_note |
| reporting_log_question |
| scrub_request |
| session |
| setting |
| skill |
| sms_pre_survey_988 |
| sso_id_entry |
| supervisor_assignment_log |
| supervisor_mode_log |
| survey |
| survey_question |
| survey_question_dependency |
| tag |
| term |
| texter_feedback |
| texter_feedback_counselors |
| texter_feedback_redaction |
| texter_note |
| texter_survey_response |
| texter_survey_response_value_extension |
| transfer |
| TransferRequest |
| two_factor_cookie |
| user_contact_info |
| user_language |
| user_preference |
| user_profile |
| user_profile_field |
| user_profile_section |
| warning |
