"""Fire drill of the quality gate (step 7.3): put a poison row into bronze, measure gold, take it out.

The row is a line of a real order of shop day 2026-09-26 with a null p_id, aimed at the
not_null test of stg_order_items.p_id. It lives in its own file next to the extractor's,
so rerunning the extractor for that day does not remove it; only `remove` does.

    python orchestration/drills/poison_row.py add      # upload the poison file
    python orchestration/drills/poison_row.py measure  # bronze and gold for that day
    python orchestration/drills/poison_row.py remove   # delete the poison file

Reads BUCKET from the repository's .env; uses your own Google login.
"""

import io
import sys
from datetime import datetime, timezone
from pathlib import Path

import pyarrow as pa
import pyarrow.parquet as pq
from google.cloud import bigquery, storage

PROJECT = "data-engineering-i2"
SHOP_DAY = "2026-09-26"  # the run of 2026-11-04, lag 39 days
ORDER_ID = 225406  # first order of that day in PostgreSQL
POISON = {"order_id": ORDER_ID, "p_id": None, "qty": 1000, "price_at_purchase": 99.99}
PATH = f"bronze/extract_day/order_items/order_date={SHOP_DAY}/poison.parquet"

# Same columns and types as ingestion/extract_day.py writes.
SCHEMA = pa.schema([
    ("order_id", pa.int64()),
    ("p_id", pa.string()),
    ("qty", pa.int64()),
    ("price_at_purchase", pa.float64()),
    ("_extracted_at", pa.timestamp("us", tz="UTC")),
])


def bucket():
    env = Path(__file__).resolve().parents[2] / ".env"
    name = next(line.split("=", 1)[1].strip() for line in env.read_text().splitlines() if line.startswith("BUCKET="))
    return storage.Client(project=PROJECT).bucket(name)


def add():
    buffer = io.BytesIO()
    row = dict(POISON, _extracted_at=datetime.now(timezone.utc))
    pq.write_table(pa.Table.from_pylist([row], schema=SCHEMA), buffer)
    blob = bucket().blob(PATH)
    blob.upload_from_string(buffer.getvalue(), content_type="application/octet-stream")
    print(f"added: gs://{blob.bucket.name}/{PATH} ({POISON})")


def remove():
    blob = bucket().blob(PATH)
    if blob.exists():
        blob.delete()
        print(f"removed: gs://{blob.bucket.name}/{PATH}")
    else:
        print("nothing to remove: no poison file")


def measure():
    bq = bigquery.Client(project=PROJECT, location="europe-west1")
    queries = {
        "bronze, null p_id lines": f"""
            select count(*) from `{PROJECT}.toes_bronze.extract_day_order_items`
            where order_date = '{SHOP_DAY}' and p_id is null""",
        "silver stg_order_items, null p_id lines": f"""
            select count(*) from `{PROJECT}.toes_silver.stg_order_items`
            where order_id = {ORDER_ID} and p_id is null""",
        "gold fct_daily_demand (rows, units, revenue, null p_id rows)": f"""
            select format('%d | %d | %.2f | %d', count(*), sum(units_sold), sum(revenue), countif(p_id is null))
            from `{PROJECT}.toes_gold.fct_daily_demand` where order_date = '{SHOP_DAY}'""",
        "gold table last rebuilt": f"""
            select string(timestamp_millis(last_modified_time), 'UTC')
            from `{PROJECT}.toes_gold.__TABLES__` where table_id = 'fct_daily_demand'""",
    }
    print(f"shop day {SHOP_DAY}, measured {datetime.now(timezone.utc):%Y-%m-%d %H:%M} UTC")
    for label, sql in queries.items():
        value = next(iter(bq.query(sql).result()))[0]
        print(f"  {label}: {value}")


if __name__ == "__main__":
    actions = {"add": add, "remove": remove, "measure": measure}
    if len(sys.argv) != 2 or sys.argv[1] not in actions:
        sys.exit(f"usage: {sys.argv[0]} {'|'.join(actions)}")
    actions[sys.argv[1]]()
