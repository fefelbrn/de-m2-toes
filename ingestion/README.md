# Ingestion

Arrives in **L03 · Batch, streaming, CDC**: the pipelines that bring Albert's
Marketplace's data into the bronze layer.

In **L06** each ingestion job gets its Dockerfile here.

| Folder | What |
|---|---|
| [`airbyte/`](airbyte/README.md) | Connection PostgreSQL → `bronze/postgres/` (issue 3.1) |
| [`batch/`](batch/) | One-off export of the CSV dump to `bronze/<table>/` (step 2) |
| [`extract_orders.py`](extract_orders.py) | Incremental extract PostgreSQL → `bronze/extract/<table>/`, cursor in `_state/` (issue 3.2) |
| [`consume_clickstream.py`](consume_clickstream.py), [`clickstream.schema.json`](clickstream.schema.json) | Kafka `clickstream` → `bronze/clickstream/emitted_date=<day>/`, rejects in `bronze/_dlq/clickstream/` (issue 3.3) |
| [`requirements.txt`](requirements.txt) | Libraries of the two scripts, pinned |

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

## consume_clickstream.py (issue 3.3)

Reads the Kafka topic `clickstream` as the consumer group `bronze-clickstream` and writes zstd Parquet into `bronze/clickstream/emitted_date=<day>/`, one file per batch (5,000 events or 30 s). Runs until Ctrl+C.

```
set -a; source .env; set +a
python ingestion/consume_clickstream.py
```

Optional settings, with their defaults: `KAFKA_BOOTSTRAP_SERVERS=localhost:9092`, `KAFKA_TOPIC=clickstream`, `KAFKA_GROUP_ID=bronze-clickstream`, `BATCH_SIZE=5000`, `BATCH_SECONDS=30`.

- **Delivery: at least once.** Auto commit is off; offsets are committed after the batch's files are in the bucket. A crash replays the batch; silver deduplicates on `event_id`.
- **Partition: `emitted_at`, not `event_time`.** The simulator's clock runs about 40 days behind (`event_time` 2026-09-17 and `emitted_at` 2026-10-26 on the same event), so `event_time` would put today's events into old partitions. `event_time` stays a column for the business date.
- **Contract: [`clickstream.schema.json`](clickstream.schema.json).** JSON Schema 2020-12, one definition per `schema_version` (`v1` today); the fields required depend on `event_type`; unknown fields are refused, so a silent change of shape is caught.
- **Dead letter queue:** an event that is not JSON, has an unknown `schema_version` or fails the schema goes to `bronze/_dlq/clickstream/failed_date=<day>/*.jsonl` with `raw`, `reason`, `failed_at`, `topic`, `partition`, `offset`.

Checked on 2026-10-30:

| Test | Result |
|---|---|
| First run | backlog in batches of 5,000 then 1,514, then a batch every 30 s; files under `emitted_date=2026-10-26`, `-29`, `-30` |
| Stop, then restart | resumed from the committed offsets: only the 93 events that arrived in between |
| `{broken json` sent into the topic | in the DLQ, `not JSON: Expecting property name enclosed in double quotes…`, partition 2, offset 4883 |
| An event missing six fields | in the DLQ, each missing field named (`event_id`, `event_time`, `emitted_at`, `session_id`, `p_id`, `price`), offset 4884; the consumer kept writing the next batches |

Not handled: a consumer stopped longer than Kafka's retention (a week) loses events; a file every 30 s makes many small files. Both are in [docs/ingestion-failure-modes.md](../docs/ingestion-failure-modes.md).
