"""Consume the clickstream topic into bronze, as Parquet partitioned by emitted_at.

Delivery guarantee: at least once. Offsets are committed only after the batch's
Parquet files and dead letters are in the bucket, so a crash replays the batch
and may write its events twice (silver deduplicates on event_id); none is lost.

Partitioned by the day of emitted_at (when the event was sent), not event_time:
the simulated clock runs weeks behind, so event_time would drop new events into
old partitions; a partition keyed on emission never changes once its day is over.

Events that fail clickstream.schema.json (picked by schema_version) go to
bronze/_dlq/clickstream/ with the raw message, the reason and the time, and the
flow goes on.

    set -a; source .env; set +a
    python ingestion/consume_clickstream.py      # Ctrl+C to stop
"""

import io
import json
import os
import uuid
from datetime import datetime, timezone
from pathlib import Path

import pyarrow as pa
import pyarrow.parquet as pq
from confluent_kafka import Consumer, KafkaException
from google.cloud import storage
from jsonschema import Draft202012Validator

BOOTSTRAP = os.environ.get("KAFKA_BOOTSTRAP_SERVERS", "localhost:9092")
TOPIC = os.environ.get("KAFKA_TOPIC", "clickstream")
GROUP_ID = os.environ.get("KAFKA_GROUP_ID", "bronze-clickstream")
BUCKET = os.environ["BUCKET"]
BATCH_SIZE = int(os.environ.get("BATCH_SIZE", "5000"))
BATCH_SECONDS = float(os.environ.get("BATCH_SECONDS", "30"))

SCHEMA = json.loads((Path(__file__).parent / "clickstream.schema.json").read_text())
VALIDATORS = {1: Draft202012Validator({**SCHEMA, "$ref": "#/$defs/v1"})}

# Bronze keeps the event's values as sent; items stays a JSON string.
COLUMNS = pa.schema([
    ("event_id", pa.string()),
    ("event_type", pa.string()),
    ("schema_version", pa.int64()),
    ("event_time", pa.string()),
    ("emitted_at", pa.string()),
    ("session_id", pa.string()),
    ("buyer_id", pa.string()),
    ("p_id", pa.string()),
    ("qty", pa.int64()),
    ("price", pa.float64()),
    ("order_id", pa.int64()),
    ("payment_method", pa.string()),
    ("amount", pa.float64()),
    ("currency", pa.string()),
    ("items", pa.string()),
    ("kafka_partition", pa.int32()),
    ("kafka_offset", pa.int64()),
])


def check(message):
    """The event as a dict and None, or None and the reason it was rejected."""
    try:
        event = json.loads(message.value())
    except (TypeError, ValueError) as error:
        return None, f"not JSON: {error}"
    if not isinstance(event, dict):
        return None, "not a JSON object"
    validator = VALIDATORS.get(event.get("schema_version"))
    if validator is None:
        return None, f"unknown schema_version: {event.get('schema_version')!r}"
    errors = sorted(validator.iter_errors(event), key=lambda e: (e.validator == "unevaluatedProperties", list(map(str, e.absolute_path))))
    if errors:
        return None, "; ".join(f"{'/'.join(map(str, e.absolute_path)) or 'event'}: {e.message}" for e in errors)
    return event, None


def to_row(event, message):
    row = {name: event.get(name) for name in COLUMNS.names}
    row["items"] = json.dumps(event["items"]) if "items" in event else None
    row["kafka_partition"] = message.partition()
    row["kafka_offset"] = message.offset()
    return row


def dead_letter(message, reason, failed_at):
    raw = message.value()
    return {
        "raw": raw.decode("utf-8", errors="replace") if raw is not None else None,
        "reason": reason,
        "failed_at": failed_at,
        "topic": message.topic(),
        "partition": message.partition(),
        "offset": message.offset(),
    }


def write_batch(bucket, rows, dead, now):
    """One Parquet file per emitted_at day, one JSON Lines file for the dead letters."""
    name = f"{now:%Y%m%dT%H%M%S}-{uuid.uuid4().hex[:8]}"
    for day in sorted({row["emitted_at"][:10] for row in rows}):
        table = pa.Table.from_pylist([r for r in rows if r["emitted_at"][:10] == day], schema=COLUMNS)
        buffer = io.BytesIO()
        pq.write_table(table, buffer, compression="zstd")
        bucket.blob(f"bronze/clickstream/emitted_date={day}/{name}.parquet").upload_from_string(buffer.getvalue(), content_type="application/octet-stream")
    if dead:
        lines = "".join(json.dumps(d) + "\n" for d in dead)
        bucket.blob(f"bronze/_dlq/clickstream/failed_date={now:%Y-%m-%d}/{name}.jsonl").upload_from_string(lines, content_type="application/x-ndjson")


def main():
    bucket = storage.Client(project=os.environ.get("GCP_PROJECT_ID") or None).bucket(BUCKET)
    consumer = Consumer({
        "bootstrap.servers": BOOTSTRAP,
        "group.id": GROUP_ID,
        "enable.auto.commit": False,
        "auto.offset.reset": "earliest",
    })
    consumer.subscribe([TOPIC])
    try:
        while True:
            messages = consumer.consume(num_messages=BATCH_SIZE, timeout=BATCH_SECONDS)
            if not messages:
                print("no new event", flush=True)
                continue
            now = datetime.now(timezone.utc)
            rows, dead = [], []
            for message in messages:
                if message.error():
                    raise KafkaException(message.error())
                event, reason = check(message)
                if event is None:
                    dead.append(dead_letter(message, reason, now.isoformat()))
                else:
                    rows.append(to_row(event, message))
            write_batch(bucket, rows, dead, now)
            consumer.commit(asynchronous=False)
            print(f"{len(rows)} events, {len(dead)} dead letters, offsets committed", flush=True)
    except KeyboardInterrupt:
        print("stopped; events not committed will be read again", flush=True)
    finally:
        consumer.close()


if __name__ == "__main__":
    main()
