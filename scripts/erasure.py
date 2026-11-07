"""Erasure of one customer from bronze (step 10.3, docs/runbooks/erasure.md).

    python scripts/erasure.py find  <c_id>   # every bronze file and row holding the person; changes nothing
    python scripts/erasure.py erase <c_id>   # rewrites each of those files without the person's rows

A customer is `c_id` in the shop's customer tables and `buyer_id` everywhere else.
From those rows we follow the keys that lead back to the person: their addresses,
payment methods, orders, reviews and carts. Every file under bronze/ is read:
Parquet by column, the clickstream dead-letter queue as text.

Not followed: session_id. On 2026-11-07 the same four clickstream events (same
event_id, same session) were in bronze twice, once under this customer and once
under another; following the session would have erased the other person's rows.

Reads BUCKET from the repository's .env; uses your own Google login.
"""

import io
import json
import sys
from collections import defaultdict
from pathlib import Path

import pyarrow.compute as pc
import pyarrow.parquet as pq
from google.cloud import storage

PROJECT = "data-engineering-i2"

PERSON_COLUMNS = ("c_id", "buyer_id")
# Column holding a linked key -> the key's name. Found on the person's own rows,
# then searched everywhere (an order's lines, a review's images, an address's details).
LINKED = {
    "address_id": "address_id",
    "payment_id": "payment_id",
    "order_id": "order_id",
    "review_id": "review_id",
    "cart_id": "cart_id",
}
# Rows found through a linked key are the person's only in these tables; elsewhere
# the key is shared (a payment_id on an order is the payment method, kept on the order).
LINKED_ONLY_IN = {
    "address_id": ("shipping_details",),
    "payment_id": ("payment_details",),
    "order_id": ("order_items", "payment", "shipment", "returns"),
    "review_id": ("product_reviews", "review_images", "seller_reviews"),
    "cart_id": ("cart_items",),
}


def bucket():
    env = Path(__file__).resolve().parents[1] / ".env"
    name = next(line.split("=", 1)[1].strip() for line in env.read_text().splitlines() if line.startswith("BUCKET="))
    return storage.Client(project=PROJECT).bucket(name)


def table_name(path):
    """bronze/postgres/orders/ingest_date=…/0.parquet -> orders."""
    parts = path.split("/")
    return parts[2] if parts[1] in ("postgres", "extract", "extract_day", "_dlq") else parts[1]


def as_strings(column):
    return pc.cast(column, "string")


def person_mask(table, name, person, keys):
    """Rows of this file that belong to the person, and the linked keys they carry."""
    mask = None
    for col in table.column_names:
        if col in PERSON_COLUMNS:
            hit = pc.equal(as_strings(table[col]), person)
        elif col in LINKED and name in LINKED_ONLY_IN[col] and keys[LINKED[col]]:
            hit = pc.is_in(as_strings(table[col]), value_set=pc.cast(list(keys[LINKED[col]]), "string"))
        else:
            continue
        hit = pc.fill_null(hit, False)
        mask = hit if mask is None else pc.or_(mask, hit)
    return mask


def scan(b, person):
    """Two passes: the person's own rows give the linked keys, the second pass finds everything."""
    keys = defaultdict(set)
    blobs = [x for x in b.client.list_blobs(b, prefix="bronze/") if x.name.endswith((".parquet", ".jsonl"))]
    tables = {}
    for blob in blobs:
        if blob.name.endswith(".parquet"):
            tables[blob.name] = pq.read_table(io.BytesIO(blob.download_as_bytes()))
    for path, table in tables.items():
        own = None
        for col in PERSON_COLUMNS:
            if col in table.column_names:
                hit = pc.fill_null(pc.equal(as_strings(table[col]), person), False)
                own = hit if own is None else pc.or_(own, hit)
        if own is None or not pc.any(own).as_py():
            continue
        rows = table.filter(own)
        for col, key in LINKED.items():
            if col in rows.column_names:
                keys[key].update(v for v in as_strings(rows[col]).to_pylist() if v is not None)
    found = []
    for path, table in tables.items():
        mask = person_mask(table, table_name(path), person, keys)
        if mask is not None:
            n = pc.sum(mask).as_py() or 0
            if n:
                found.append((path, n, table.num_rows, mask))
    for blob in blobs:
        if blob.name.endswith(".jsonl"):
            lines = blob.download_as_text().splitlines()
            hits = [i for i, line in enumerate(lines) if f'"{person}"' in line or f": {person}," in line]
            if hits:
                found.append((blob.name, len(hits), len(lines), hits))
    return keys, found, tables


def find(person):
    b = bucket()
    keys, found, _ = scan(b, person)
    print(f"customer {person}: linked keys", {k: sorted(v) for k, v in keys.items()})
    for path, n, total, _ in sorted(found):
        print(f"{n:>5} of {total:>7} rows  gs://{b.name}/{path}")
    print(f"{len(found)} files, {sum(n for _, n, _, _ in found)} rows")


def erase(person):
    b = bucket()
    _, found, tables = scan(b, person)
    for path, n, total, mask in sorted(found):
        blob = b.blob(path)
        if path.endswith(".parquet"):
            kept = tables[path].filter(pc.invert(mask))
            out = io.BytesIO()
            pq.write_table(kept, out)
            blob.upload_from_string(out.getvalue(), content_type="application/octet-stream")
        else:
            lines = blob.download_as_text().splitlines()
            kept = [line for i, line in enumerate(lines) if i not in set(mask)]
            blob.upload_from_string("\n".join(kept) + ("\n" if kept else ""), content_type="application/x-ndjson")
        print(f"rewrote gs://{b.name}/{path}: {total} -> {total - n} rows")
    print(f"{len(found)} files rewritten")


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("find", "erase"):
        sys.exit(__doc__)
    {"find": find, "erase": erase}[sys.argv[1]](sys.argv[2])
