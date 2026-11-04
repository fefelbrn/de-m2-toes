# Orchestration

The pipeline runs in our own Airflow ([orchestration/](../orchestration/docker-compose.yml), UI on http://localhost:8088), one DAG: [`toes_daily`](../orchestration/dags/toes_daily.py), `@daily`, one run at a time (`max_active_runs=1`).

```
extract_orders ──┐
                 ├──> dbt_run ──> dbt_test
extract_order_items ┘
```

Every task starts one of our step-6 images (`toes-ingestion`, `toes-dbt`, tag `f56c098`) and learns which day it covers from the run, never from the clock: `RUN_DATE={{ data_interval_start | ds }}`. In Airflow 3, `@daily` starts the interval at the run's own date, so the run of 2026-11-04 has `RUN_DATE=2026-11-04`.

**The shop's clock runs behind ours.** The source generator dates its orders 39 days in the past (measured on 2026-11-03), so the extractor copies shop day `RUN_DATE − SOURCE_LAG_DAYS` (39): the run of 2026-11-04 copies the orders of 2026-09-26.

## Idempotency: why running a task twice is safe

BigQuery does not enforce uniqueness ([L04](warehouse-tuning.md)), so no line below leans on a primary key. The full decision is [ADR-0007](adr/0007-idempotency.md).

| Task | What it writes | Why running it twice is safe |
|---|---|---|
| `extract_orders` | `gs://…/bronze/extract_day/orders/order_date=<shop day>/orders.parquet`, read as `toes_bronze.extract_day_orders` | **Partition replaced.** The object name depends on the run's day only, so a rerun uploads the same name and Cloud Storage replaces the whole object: readers see the old file or the new one, never half of one, never both. A day with no rows still writes an empty file, so a rerun after rows vanished upstream removes them. |
| `extract_order_items` | `gs://…/bronze/extract_day/order_items/order_date=<shop day>/order_items.parquet`, read as `toes_bronze.extract_day_order_items` | **Partition replaced**, same as above. Lines carry no date of their own: the query joins them to their order and takes its `order_date`, so a line always lands in its order's partition. |
| `dbt_run` | the 8 staging views in `toes_silver` | **`CREATE OR REPLACE VIEW`**, and inside the two order views a **dedup on the business key**: Airbyte's copies (`bronze/postgres/`) and the extractor's are stacked, and `qualify row_number() over (partition by order_id …) = 1` keeps the latest (`order_id, p_id` for lines). Measured 2026-11-04: shop day 2026-09-21 is in both sources (249 orders each), `stg_orders` holds 249. |
| `dbt_run` | `toes_silver.int_order_lines` and the 4 gold tables | **`CREATE OR REPLACE TABLE`** (dbt's `table` materialisation on BigQuery): the new table is built and swapped in by one statement, so a rerun rebuilds it from staging, it never adds to it. |
| `dbt_test` | nothing (no `store_failures`) | Reads only. It is also what checks the two dedups above on every run: `unique` on `stg_orders.order_id` and on `stg_order_items.order_line_id`. |
| `on_failure_callback` | a GitHub issue | **Not idempotent.** Each final failure opens a new issue, so a rerun that fails again opens a second one. Accepted: the duplicate is an alert, not data, and the title (`Pipeline failed: <task>, <day>`) makes it visible. |

Outside the DAG, Airbyte still syncs the same tables into `bronze/postgres/` on its own schedule and only appends. That is safe for the same reason as `dbt_run`: staging keeps one copy per key.

**What a rerun does not fix.** If `dbt_run` fails halfway, the tables it already replaced are new and the others are old, so gold can mix two days until the rerun finishes. Rerunning is still safe (every model is rebuilt in full); in the meantime gold is inconsistent, not duplicated.

## Retries and the failure alert

| Task | Retries | Delay | Why |
|---|---|---|---|
| `extract_orders`, `extract_order_items` | 2 | 5 min, then 10 (doubling, capped at 30) | What breaks here is PostgreSQL restarting or the network: minutes, not seconds. A 5-second retry would fail three times in a row. |
| `dbt_run`, `dbt_test` | 1 | 5 min | A failed model or test fails again with the same data; the one retry is for BigQuery's own transient errors. |

Every task also stops after 30 minutes (`execution_timeout`), so a hung container fails instead of blocking the next day.

**The alert** is [`open_issue`](../orchestration/dags/toes_alerts.py), set as `on_failure_callback`: it fires once a task has failed for the last time, never on a retry. It opens an issue in this repository, `Pipeline failed: <task>, <day>`, with the error's last line and a link to the task log, assigned to the person on call; GitHub emails them.

- **Who sees it:** Féliz Luberne (@fefelbrn), on call for step 7. The token lives in `orchestration/.env` only (fine-grained, this repository, Issues read and write, 30 days).
- **What they do:** the same day, open the log link, follow [the failed-run runbook](runbooks/failed-run.md), rerun once the cause is fixed (the table above says it is safe), and close the issue with one line saying what broke.
- **When the token is missing**, the callback logs `alert not sent: TOES_ALERT_GITHUB_TOKEN is empty` and the alert is lost: check it after each rotation.

## Quality gate

*Step 7.3: the poison row, which test failed, whether the run went red, whether the alert arrived, what reached the marts; then the same with `dbt build`.*

## Back-fill

*Step 7.3: the range, the prediction written before the run, the actual counts, and why they differ if they do.*

## First scheduled run

`scheduled__2026-11-04`, started by the scheduler on 2026-11-04 with no manual step, all four tasks green:

| | Predicted from PostgreSQL before the run | Got |
|---|---|---|
| `extract_orders`, shop day 2026-09-26 | 259 orders | 259 |
| `extract_order_items` | 432 lines | 432 |
| `dbt_run` | | 13 models, 0 errors |
| `dbt_test` | | 70 pass, 1 warn (`ac7_no_unexplained_free_sale`), 0 errors |
