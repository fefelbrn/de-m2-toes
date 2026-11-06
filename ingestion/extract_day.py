"""Copy one business day of orders, or of their lines, from PostgreSQL into bronze.

The day comes from the scheduler, never from the clock: RUN_DATE is the run's
data interval start, and the shop's clock runs SOURCE_LAG_DAYS behind ours
(39 days, measured on 2026-11-03), so the day copied is RUN_DATE minus the lag.

    TABLE=orders RUN_DATE=2026-10-30 python ingestion/extract_day.py

Writes bronze/extract_day/<table>/order_date=<day>/<table>.parquet. The object
name depends on the day only, so a rerun replaces the file instead of adding a
second one: running a day twice leaves one copy of it (issue 7.2). A day with
no rows still gets a file, empty, so a rerun after rows were removed upstream
replaces the old ones.
"""

import io
import os
from datetime import date, datetime, timedelta, timezone

import pyarrow as pa
import pyarrow.parquet as pq
from google.cloud import storage

from extract_orders import connect

BUCKET = os.environ["BUCKET"]
TABLE = os.environ["TABLE"]
RUN_DATE = date.fromisoformat(os.environ["RUN_DATE"])
SOURCE_LAG_DAYS = int(os.environ.get("SOURCE_LAG_DAYS", "39"))

# Same column types as Airbyte's files in bronze/postgres/, so silver can stack both.
QUERIES = {
    "orders": (
        "SELECT order_id, buyer_id, payment_id, discount_id FROM orders WHERE order_date = %s ORDER BY order_id",
        pa.schema([
            ("order_id", pa.int64()),
            ("buyer_id", pa.string()),
            ("payment_id", pa.int64()),
            ("discount_id", pa.int64()),
            ("_extracted_at", pa.timestamp("us", tz="UTC")),
        ]),
    ),
    # Lines carry no date: they take their order's.
    "order_items": (
        "SELECT i.order_id, i.p_id, i.qty, i.price_at_purchase::float8 AS price_at_purchase"
        " FROM order_items i JOIN orders o USING (order_id) WHERE o.order_date = %s ORDER BY i.order_id, i.p_id",
        pa.schema([
            ("order_id", pa.int64()),
            ("p_id", pa.string()),
            ("qty", pa.int64()),
            ("price_at_purchase", pa.float64()),
            ("_extracted_at", pa.timestamp("us", tz="UTC")),
        ]),
    ),
}


def main():
    query, schema = QUERIES[TABLE]
    day = RUN_DATE - timedelta(days=SOURCE_LAG_DAYS)
    extracted_at = datetime.now(timezone.utc)

    with connect() as conn, conn.cursor() as cur:
        cur.execute(query, (day,))
        columns = [c.name for c in cur.description]
        rows = [dict(zip(columns, row), _extracted_at=extracted_at) for row in cur.fetchall()]

    buffer = io.BytesIO()
    pq.write_table(pa.Table.from_pylist(rows, schema=schema), buffer, compression="zstd")
    path = f"bronze/extract_day/{TABLE}/order_date={day.isoformat()}/{TABLE}.parquet"
    bucket = storage.Client(project=os.environ.get("GCP_PROJECT_ID") or None).bucket(BUCKET)
    bucket.blob(path).upload_from_string(buffer.getvalue(), content_type="application/octet-stream")
    print(f"{TABLE}: {len(rows)} rows for shop day {day} (run {RUN_DATE}, lag {SOURCE_LAG_DAYS} days) -> gs://{BUCKET}/{path}")


if __name__ == "__main__":
    main()
