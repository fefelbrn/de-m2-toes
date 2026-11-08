# Orchestration

The pipeline runs in our own Airflow ([orchestration/](../orchestration/docker-compose.yml), UI on http://localhost:8088), one DAG: [`toes_daily`](../orchestration/dags/toes_daily.py), `@daily`, one scheduled run at a time (`max_active_runs=1`; a back-fill needs its own limit, see [Back-fill](#back-fill)).

```
extract_orders ──────┐
                     ├──> dbt_build
extract_order_items ─┘
```

Every task starts one of our step-6 images (`toes-ingestion:f56c098`, `toes-dbt:15c0437` since 2026-11-08) and learns which day it covers from the run, never from the clock: `RUN_DATE={{ data_interval_start | ds }}`. In Airflow 3, `@daily` starts the interval at the run's own date, so the run of 2026-11-04 has `RUN_DATE=2026-11-04`.

**The shop's clock runs behind ours.** The source generator dates its orders 39 days in the past (measured on 2026-11-03), so the extractor copies shop day `RUN_DATE − SOURCE_LAG_DAYS` (39): the run of 2026-11-04 copies the orders of 2026-09-26.

## Idempotency: why running a task twice is safe

BigQuery does not enforce uniqueness ([L04](warehouse-tuning.md)), so no line below leans on a primary key. The full decision is [ADR-0007](adr/0007-idempotency.md).

| Task | What it writes | Why running it twice is safe |
|---|---|---|
| `extract_orders` | `gs://…/bronze/extract_day/orders/order_date=<shop day>/orders.parquet`, read as `toes_bronze.extract_day_orders` | **Partition replaced.** The object name depends on the run's day only, so a rerun uploads the same name and Cloud Storage replaces the whole object: readers see the old file or the new one, never half of one, never both. A day with no rows still writes an empty file, so a rerun after rows vanished upstream removes them. |
| `extract_order_items` | `gs://…/bronze/extract_day/order_items/order_date=<shop day>/order_items.parquet`, read as `toes_bronze.extract_day_order_items` | **Partition replaced**, same as above. Lines carry no date of their own: the query joins them to their order and takes its `order_date`, so a line always lands in its order's partition. |
| `dbt_build` | the 8 staging views in `toes_silver` | **`CREATE OR REPLACE VIEW`**, and inside the two order views a **dedup on the business key**: Airbyte's copies (`bronze/postgres/`) and the extractor's are stacked, and `qualify row_number() over (partition by order_id …) = 1` keeps the latest (`order_id, p_id` for lines). Measured 2026-11-04: shop day 2026-09-21 is in both sources (249 orders each), `stg_orders` holds 249; the back-fill below added a second copy of four more days and changed nothing. |
| `dbt_build` | `toes_silver.int_order_lines` and the 4 gold tables | **`CREATE OR REPLACE TABLE`** (dbt's `table` materialisation on BigQuery): the new table is built and swapped in by one statement, so a rerun rebuilds it from staging, it never adds to it. Measured: after the poison row was removed, one rerun brought `fct_daily_demand` back to the exact figures it had before. |
| `dbt_build` | the seeds in `toes_silver` (`categories`, …) | **Full reload**: dbt seed drops the rows and loads the CSV again, so a rerun loads the same file. Safe in sequence, **not in parallel**: two builds loading the same seed at once fail (see [Back-fill](#back-fill)). |
| `dbt_build` (tests) | nothing (no `store_failures`) | Reads only. It is also what checks the two dedups above on every run: `unique` on `stg_orders.order_id` and on `stg_order_items.order_line_id`. |
| `on_failure_callback` | a GitHub issue | **Not idempotent.** Each final failure opens a new issue, so a rerun that fails again opens a second one. Accepted: the duplicate is an alert, not data, and the title (`Pipeline failed: <task>, <day>`) makes it visible. |

Outside the DAG, Airbyte still syncs the same tables into `bronze/postgres/` on its own schedule and only appends; it even holds duplicates of its own (262 rows for shop day 2026-09-18, 259 orders). That is safe for the same reason as `dbt_build`: staging keeps one copy per key.

**What a rerun does not fix.** If `dbt_build` fails halfway, the tables it already replaced are new and the others are old, so gold can mix two days until the rerun finishes. Rerunning is still safe (every model is rebuilt in full); in the meantime gold is inconsistent, not duplicated.

## Retries and the failure alert

| Task | Retries | Base delay | Why |
|---|---|---|---|
| `extract_orders`, `extract_order_items` | 2 | 5 min, doubling, capped at 30 | What breaks here is PostgreSQL restarting or the network: minutes, not seconds. A 5-second retry would fail three times in a row. |
| `dbt_build` | 1 | 5 min | A failed model or test fails again with the same data; the one retry is for BigQuery's own transient errors. |

**What the delay really is (measured 2026-11-04).** With `retry_exponential_backoff`, Airflow 3.3 waits `5 min × 2^(try_number − 1)`, plus a random margin of up to as much again, capped at `max_retry_delay` (30 min). `try_number` counts every attempt of the task instance, manual clears included: in the fire drill, `dbt_build` had been cleared once before, so its one retry waited **18 minutes**, not 5. A first attempt that fails waits 5 to 10 minutes.

Every task also stops after 30 minutes (`execution_timeout`), so a hung container fails instead of blocking the next day.

**The alert** is [`open_issue`](../orchestration/dags/toes_alerts.py), set as `on_failure_callback`: it fires once a task has failed for the last time, never on a retry. It opens an issue in this repository, `Pipeline failed: <task>, <day>`, with the error's last line and a link to the task log, assigned to the person on call; GitHub emails them. Fired twice on 2026-11-04, both received: [#94](https://github.com/fefelbrn/de-M2-toes/issues/94) and [#95](https://github.com/fefelbrn/de-M2-toes/issues/95).

- **Who sees it:** Féliz Luberne (@fefelbrn), on call for step 7. The token lives in `orchestration/.env` only (fine-grained, this repository, Issues read and write, 30 days).
- **What they do:** the same day, open the log link, follow [the failed-run runbook](runbooks/failed-run.md), rerun once the cause is fixed (the table above says it is safe), and close the issue with one line saying what broke.
- **What the alert does not say:** the error line is the container's exit (`Docker container failed: {'StatusCode': 1}`), not the failed test; the test is in the log. "Failed after N attempts" counts manual clears too.
- **When the token is missing**, the callback logs `alert not sent: TOES_ALERT_GITHUB_TOKEN is empty` and the alert is lost: check it after each rotation.

## Quality gate

The gate is dbt's tests, run by the scheduler. Fired on 2026-11-04 with [`orchestration/drills/poison_row.py`](../orchestration/drills/poison_row.py), against our own `not_null` test on `stg_order_items.p_id`.

**The poison row:** one line of a real order of shop day 2026-09-26 (`order_id` 225406) with `p_id` null, `qty` 1000, `price_at_purchase` 99.99, in its own file `bronze/extract_day/order_items/order_date=2026-09-26/poison.parquet` (rerunning the extractor does not remove it). Then the run of 2026-11-04, which covers that day, was cleared and ran again.

`fct_daily_demand` for 2026-09-26, as rows | units | revenue | rows with a null `p_id`:

| | DAG ran | Result | Alert | `fct_daily_demand`, 2026-09-26 |
|---|---|---|---|---|
| Before | | | | 427 \| 1,382 \| 39,010.47 \| 0 |
| **1. Alarm** | `dbt run`, then `dbt test` | `dbt_run` green, `dbt_test` red: 5 tests failed, `not_null` on `p_id` and `order_line_id` in `stg_order_items`, `int_order_lines`, and on `fct_daily_demand.p_id` | [#94](https://github.com/fefelbrn/de-M2-toes/issues/94), received | **428 \| 2,382 \| 139,000.47 \| 1**: the bad number reached the mart, +99,990 of revenue that does not exist |
| Poison removed, rerun | `dbt build` | green, 84 pass | | 427 \| 1,382 \| 39,010.47 \| 0, rebuilt 19:43:56 |
| **2. Lock** | `dbt build` | red: 2 tests failed (`not_null` on `stg_order_items.p_id` and `.order_line_id`), **29 nodes skipped**, among them `int_order_lines`, `fct_daily_demand`, `dim_date` | [#95](https://github.com/fefelbrn/de-M2-toes/issues/95), received | **427 \| 1,382 \| 39,010.47 \| 0**, still the table of 19:43:56: not rebuilt |
| Poison removed, rerun | `dbt build` | green | issues closed | 427 \| 1,382 \| 39,010.47 \| 0 |

**With `dbt run` then `dbt test`, the gate was an alarm, not a lock**: dbt publishes every table first and tests after, so the poison row was in gold before any test ran. The DAG now runs one `dbt build`, which tests each model right after building it and skips everything downstream of a failure.

**Rerun on 2026-11-07, after step 9.2 grouped the `not_null` and `unique` tests into one `row_checks` per model** ([costs.md](costs.md#l09-one-optimisation-measured)), to check the grouping lets nothing through: same poison row, local `dbt build`. `FAIL 2 row_checks_stg_order_items_…` (two checks: `p_id` and `order_line_id`), `ERROR=1 SKIP=18`; the poisoned build rebuilt only `dim_product` and `dim_country`, which do not read order lines; `int_order_lines`, `dim_date` and `fct_daily_demand` were skipped. The lock holds. Poison removed, clean build: `PASS=46 WARN=1`.

**What the lock does not cover:** `stg_order_items` is a view, so the poison row was visible in silver during both states; the lock protects what is built after the test, not the model the test is on. Analysts and the ML team read gold only.

## Back-fill

**The range:** runs 2026-10-26 to 2026-10-29, which copy shop days 2026-09-17 to 2026-09-20. Closed days: the shop was at 2026-09-27, so their figures cannot move.

**The prediction, written before the run** (from PostgreSQL and BigQuery, 2026-11-04 20:05 UTC): the extractor writes each day's orders and lines; **silver and gold do not change by one row or one cent**, because Airbyte already brought these days into bronze and staging keeps one copy per key.

`airflow backfill create --dag-id toes_daily --from-date 2026-10-26 --to-date 2026-10-29 --dry-run` listed 4 runs, 2026-10-26 to 2026-10-29: both dates are included. Then it ran for real, 2026-11-04 20:27 UTC.

| Shop day | Run | Extractor, predicted (orders / lines) | Extractor, got | `stg_orders` before → after | `fct_daily_demand` lines, revenue, before → after |
|---|---|---|---|---|---|
| 2026-09-17 | 2026-10-26 | 247 / 446 | 247 / 446 | 247 → 247 | 446, 41,090.66 → 446, 41,090.66 |
| 2026-09-18 | 2026-10-27 | 259 / 507 | 259 / 507 | 259 → 259 | 507, 42,661.36 → 507, 42,661.36 |
| 2026-09-19 | 2026-10-28 | 248 / 441 | 248 / 441 | 248 → 248 | 441, 42,137.35 → 441, 42,137.35 |
| 2026-09-20 | 2026-10-29 | 237 / 406 | 237 / 406 | 237 → 237 | 406, 39,749.08 → 406, 39,749.08 |

The counts match the prediction. **What we did not predict: the four runs started together.** The DAG's `max_active_runs=1` bounds scheduled runs only; `backfill create` has its own limit, 10 by default. The four `dbt_build` ran at once and three failed loading the same seed (`Database Error in seed categories`); the one that succeeded had read all four extracted days, which is why gold was already right. The three retried later, one at a time by chance of their random delays. **Next time:** `--max-active-runs 1`, so that no two builds replace the same tables at once.

## First scheduled run

`scheduled__2026-11-04`, started by the scheduler on 2026-11-04 with no manual step, all four tasks green (the DAG still ran `dbt run` then `dbt test`):

| | Predicted from PostgreSQL before the run | Got |
|---|---|---|
| `extract_orders`, shop day 2026-09-26 | 259 orders | 259 |
| `extract_order_items` | 432 lines | 432 |
| `dbt_run` | | 13 models, 0 errors |
| `dbt_test` | | 70 pass, 1 warn (`ac7_no_unexplained_free_sale`), 0 errors |
