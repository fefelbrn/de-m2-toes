# ADR-0007: Reruns are safe by replacing, never by appending: one file per day in bronze, a key dedup in staging, full rebuilds above

- **Status:** accepted
- **Date:** 2026-11-04
- **Author:** Féliz Luberne
- **Co-authors:** Ugo Zanchi, Thomas Alaph
- **Lesson:** L07

## Context

From step 7 the pipeline runs without us ([orchestration.md](../orchestration.md)): Airflow retries a failed task, a person reruns a red day, a back-fill replays a range. So every interval will run twice sooner or later, and the question is what that does to the data.

The facts that constrain the answer:

- **BigQuery does not enforce uniqueness.** A primary key is declared, not checked (L04), so nothing in the warehouse refuses a second copy of a row.
- **Duplicates cost revenue.** L04 showed what a doubled order does to a daily sum, and step 5.2 found the source itself holds a copy of each of its first orders, `twin_offset` (111,322) ids later.
- **Two writers feed the same tables.** Airbyte appends `orders` and `order_items` into `bronze/postgres/` on its own schedule; since step 7.1 our extractor writes one shop day into `bronze/extract_day/`. Shop day 2026-09-21 is in both (249 orders each, measured 2026-11-04).
- **One interval is one partition.** A run covers one day, and the extractor copies one shop day (`RUN_DATE − 39`), never a range.
- **The tables are small.** `int_order_lines`, the biggest build, processes 129 MB ([ADR-0005](0005-materialisations.md)).

## Options considered

| Option | Works when | Breaks when | Here |
|---|---|---|---|
| **Delete, then insert, by partition** | the interval maps to one partition | an interval spans partitions, or the delete succeeds and the insert fails | Our interval is one day, one partition. Cloud Storage does both halves in one step: uploading an object under an existing name replaces it whole, so there is no moment with the partition deleted and not yet rewritten. |
| **MERGE on a business key** | you have a key you trust | the key is not unique, which L05 taught us to test for | `order_id` and (`order_id`, `p_id`) are tested `unique` on every run. We take its idea, one row per key, but as a `qualify row_number()` in a view, not a `MERGE` into a table: a view keeps no state that a rerun could corrupt. |
| **Write a new table, then swap** | the table is small enough | storage doubles during the swap | That is what dbt's `table` materialisation does on BigQuery (`CREATE OR REPLACE TABLE`). At 129 MB, doubling for a few seconds costs nothing. |
| **Accept duplicates** | never, here | always | Rejected. It is still what our alert does (below), because there the duplicate is a message, not a number. |

## Criteria

- **A failure halfway leaves no half-state.** Replacing an object, `CREATE OR REPLACE`: both are one step. A delete-then-insert in two statements, or a `MERGE` interrupted by a timeout, are not.
- **No mechanism leans on uniqueness BigQuery would have to enforce.** Every dedup is ours, and a test checks it.
- **Two writers can overlap.** Airbyte and the extractor write the same orders; only a key dedup downstream of both makes that harmless.
- **Cost and simplicity:** full rebuilds are cheap at our size; incremental `MERGE`s would add state to look after.

## Decision

Each writing task replaces what it owns and never appends: the extractor **replaces one file per shop day** (`order_date=<day>/<table>.parquet`); staging **dedups both bronze sources on the business key** in views; silver and gold **rebuild in full** with `CREATE OR REPLACE TABLE`. Per task: [orchestration.md, Idempotency](../orchestration.md#idempotency-why-running-a-task-twice-is-safe).

| Task | Mechanism | Chosen over |
|---|---|---|
| `extract_orders`, `extract_order_items` | partition replaced (one object per shop day) | append a new file per run, and dedup later |
| `dbt_build`, staging | `CREATE OR REPLACE VIEW` + dedup on `order_id` / (`order_id`, `p_id`), latest copy kept | `MERGE` into a stored bronze-union table |
| `dbt_build`, intermediate and gold | `CREATE OR REPLACE TABLE` (new table, then swap) | incremental `MERGE` on `order_id` |
| `dbt_build`, seeds | full reload of the CSV | |
| `dbt_build`, tests | writes nothing | |
| `on_failure_callback` | none: a new GitHub issue per final failure | look up an open issue for the same task and day first |

## Consequences

- **Easier:** any day can be rerun, retried or back-filled with the same command and no clean-up first; the runbook can answer "is it safe to rerun?" with yes ([failed-run.md](../runbooks/failed-run.md)).
- **Harder:** every run rebuilds all of silver and gold, so the cost grows with history, not with the day. If `dbt_build` fails halfway, gold mixes new and old tables until the rerun ends: inconsistent for a while, never duplicated.
- **Reruns are safe in sequence, not in parallel.** Two builds of different days replace the same silver and gold tables and reload the same seeds; on 2026-11-04 a back-fill started four at once and three failed on `seed categories`. The DAG's `max_active_runs=1` only bounds scheduled runs, so every back-fill takes `--max-active-runs 1` ([orchestration.md, Back-fill](../orchestration.md#back-fill)).
- **The one we are least sure about: the extractor's day.** A rerun of an interval copies the same shop day only while `SOURCE_LAG_DAYS` stays 39, and the shop's clock drifts: on 2026-11-04 it had reached 2026-09-27 when 39 days predicted 2026-09-26. Two things can go wrong, neither a double count (the file is replaced and staging dedups on the key): if the day is still open when copied, the file misses its last orders until a rerun; if someone changes the lag, an old interval reruns onto a different shop day and leaves the first file in place. The fix, when we get to it: read the shop day from the source (`max(order_date)` of closed days) rather than from a constant.
- **Watch, and what would change the decision:**
  - **`int_order_lines` build above 1 minute or 10 GB** (129 MB today): make it incremental, with `MERGE` on `order_id`, and add a test that `order_id` stays unique after the merge.
  - **The `unique` test on `stg_orders.order_id` or `stg_order_items.order_line_id` fails**: the key is no longer one we trust, and the staging dedup is hiding something; stop and look before rerunning.
  - **An interval wider than one day** (weekly runs, a back-fill by range in one task): the "one interval, one partition" premise breaks; replace each day the interval covers, not one.
