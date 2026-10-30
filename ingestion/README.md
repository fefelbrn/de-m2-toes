# Ingestion

Arrives in **L03 · Batch, streaming, CDC**: the pipelines that bring Albert's
Marketplace's data into the bronze layer.

In **L06** each ingestion job gets its Dockerfile here.

| Folder | What |
|---|---|
| [`airbyte/`](airbyte/README.md) | Connection PostgreSQL → `bronze/postgres/` (issue 3.1) |
| [`batch/`](batch/) | One-off export of the CSV dump to `bronze/<table>/` (step 2) |
| [`extract_orders.py`](extract_orders.py) | Incremental extract PostgreSQL → `bronze/extract/<table>/`, cursor in `_state/` (issue 3.2) |

## extract_orders.py (issue 3.2)

Plain SQL through psycopg 3, no ORM. Settings and credentials come from the environment (`.env`, see `.env.example`); libraries are pinned in [`requirements.txt`](requirements.txt).

```
set -a; source .env; set +a
python ingestion/extract_orders.py
```

Reads the rows whose `order_id` is above the cursor, writes them as one zstd Parquet file under `bronze/extract/orders/ingest_date=<day>/orders_<first>-<last>.parquet`, then saves the cursor in `gs://data-engineering-i2-toes-futcn/_state/extract_orders.json`. The cursor sits outside `bronze/` so the lifecycle rules do not move it to Nearline. The file is written before the cursor moves: a crash in between rewrites the same file on a same-day rerun (at least once).

Checked on 2026-10-29:

| Test | Result |
|---|---|
| First run | 223 424 rows, `order_id` 1 to 223 424, one file of 4.78 MiB, cursor 223 424 |
| Rerun at once | `no row after order_id = 223424`, nothing written |
| Two orders inserted, rerun | 2 rows, `order_id` 223 425 to 223 426, second file, cursor 223 426 |
| Database stopped | retries after 1, 2, 4, 8 s, then `gave up after 5 attempts`, exit code 1, 17 s |
| Database restarted during the retries | next attempt connected, run finished |

Not handled: `orders` has no `updated_at`, so an order changed after it was copied is not read again. A rerun on another day writes the same rows under a new `ingest_date`; silver deduplicates on `order_id`.
