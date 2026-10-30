"""Copy new rows of one PostgreSQL table into bronze, incrementally.

Reads the rows whose cursor column is above the last value copied, writes them
as one Parquet file under bronze/extract/<table>/ingest_date=<day>/, then moves
the cursor, kept in gs://<bucket>/_state/extract_<table>.json.

Every setting comes from the environment (see .env.example):

    set -a; source .env; set +a
    python ingestion/extract_orders.py

The file is written before the cursor moves, and its name comes from the rows
it holds, so a run that dies in between rewrites the same file on a same-day
rerun. Rows changed after they were copied are not read again.
"""

import io
import json
import os
import sys
import time
from datetime import date, datetime, timezone

import psycopg
import pyarrow as pa
import pyarrow.parquet as pq
from google.cloud import storage
from psycopg import sql

DATABASE_URL = os.environ["DATABASE_URL"]
BUCKET = os.environ["BUCKET"]
TABLE = os.environ.get("TABLE", "orders")
CURSOR_COLUMN = os.environ.get("CURSOR_COLUMN", "order_id")

MAX_ATTEMPTS = 5
STATE_PATH = f"_state/extract_{TABLE}.json"


def connect():
    """Open a connection, retrying with a doubling delay, then give up."""
    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            return psycopg.connect(DATABASE_URL, connect_timeout=10)
        except psycopg.OperationalError as error:
            if attempt == MAX_ATTEMPTS:
                raise
            delay = 2 ** (attempt - 1)
            print(f"connection failed ({attempt}/{MAX_ATTEMPTS}): {error}; retry in {delay}s", file=sys.stderr)
            time.sleep(delay)


def read_cursor(bucket):
    """Last cursor value copied, or 0 on the first run."""
    blob = bucket.blob(STATE_PATH)
    if not blob.exists():
        return 0
    return json.loads(blob.download_as_text())["last_value"]


def save_cursor(bucket, last_value, rows):
    state = {
        "table": TABLE,
        "cursor_column": CURSOR_COLUMN,
        "last_value": last_value,
        "rows_last_run": rows,
        "saved_at": datetime.now(timezone.utc).isoformat(),
    }
    bucket.blob(STATE_PATH).upload_from_string(json.dumps(state, indent=2), content_type="application/json")


def extract(conn, after):
    """Rows whose cursor is above `after`, oldest first."""
    query = sql.SQL("SELECT * FROM {table} WHERE {cursor} > %s ORDER BY {cursor}").format(
        table=sql.Identifier(TABLE),
        cursor=sql.Identifier(CURSOR_COLUMN),
    )
    with conn.cursor() as cur:
        cur.execute(query, (after,))
        columns = [c.name for c in cur.description]
        rows = cur.fetchall()
    return columns, rows


def write_parquet(bucket, columns, rows, first, last):
    table = pa.Table.from_pylist([dict(zip(columns, row)) for row in rows])
    buffer = io.BytesIO()
    pq.write_table(table, buffer, compression="zstd")
    path = f"bronze/extract/{TABLE}/ingest_date={date.today().isoformat()}/{TABLE}_{first}-{last}.parquet"
    bucket.blob(path).upload_from_string(buffer.getvalue(), content_type="application/octet-stream")
    return path


def main():
    bucket = storage.Client(project=os.environ.get("GCP_PROJECT_ID") or None).bucket(BUCKET)
    after = read_cursor(bucket)

    with connect() as conn:
        columns, rows = extract(conn, after)

    if not rows:
        print(f"{TABLE}: no row after {CURSOR_COLUMN} = {after}")
        return

    position = columns.index(CURSOR_COLUMN)
    first, last = rows[0][position], rows[-1][position]
    path = write_parquet(bucket, columns, rows, first, last)
    save_cursor(bucket, last, len(rows))
    print(f"{TABLE}: {len(rows)} rows, {CURSOR_COLUMN} {first} to {last} -> gs://{BUCKET}/{path}")


if __name__ == "__main__":
    try:
        main()
    except psycopg.OperationalError as error:
        print(f"gave up after {MAX_ATTEMPTS} attempts: {error}", file=sys.stderr)
        sys.exit(1)