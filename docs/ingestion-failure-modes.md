# Ingestion failure modes

Issue 3.4 (#47). What happens to each of the three paths into bronze when something goes wrong. Last checked 2026-10-30.

| Path | Code | Writes to |
|---|---|---|
| Airbyte | [ingestion/airbyte/](../ingestion/airbyte/README.md) | `bronze/postgres/<table>/ingest_date=…/` |
| Extractor | [ingestion/extract_orders.py](../ingestion/extract_orders.py) | `bronze/extract/orders/ingest_date=…/` |
| Consumer | [ingestion/consume_clickstream.py](../ingestion/consume_clickstream.py) | `bronze/clickstream/emitted_date=…/`, rejects in `bronze/_dlq/clickstream/` |

## Coverage

| Failure | Handled? | By what | What happens if it occurs |
|---|---|---|---|
| New rows in the source | Yes | Airbyte and the extractor: integer id cursor. Consumer: offsets committed by the consumer group `bronze-clickstream` | New rows land on the next run. Tested on 2026-10-29: 2 new orders, 2 rows in a second extractor file. Tested on 2026-10-30: the consumer, stopped then restarted, read only the 93 events that arrived in between |
| Updated rows | **Not handled** (Airbyte, extractor) | Nothing: the tables have no `updated_at`, and an id cursor only sees new ids | A changed row is never read again and bronze keeps the old value. Known case: `product.stock` changes with every order. Events are never updated, so the consumer is not concerned |
| Deleted rows | **Not handled** (Airbyte, extractor) | Nothing: a cursor cannot see a row that is gone | The row stays in bronze and silver. Only change data capture would see it, see [ADR-0003](adr/0003-ingestion-modes.md) |
| Source down | Yes | Extractor: 5 attempts, 1, 2, 4, 8 s apart, then exit code 1. Airbyte: the sync fails and runs again at the next schedule. Consumer: the Kafka client reconnects on its own | Nothing is written and no cursor moves. Tested on 2026-10-29: database stopped, the extractor gave up after 17 s with exit code 1; database restarted during the retries, the run finished |
| Malformed row | Yes (consumer) | `clickstream.schema.json` checked before the row is accepted; the event goes to `bronze/_dlq/clickstream/` with the raw message, the reason, the time, its partition and offset | The flow goes on. Tested on 2026-10-30: `{broken json` and an event missing six fields both in the DLQ (partition 2, offsets 4883 and 4884), each with its reason, and the consumer kept writing the next batches. The database paths cannot receive one: PostgreSQL enforces the types |
| Schema change | Partly | Consumer: `schema_version` picks the definition, and `unevaluatedProperties: false` refuses unknown fields. Airbyte: sees new columns at the next sync. Extractor: `SELECT *`, Parquet takes whatever columns come | Consumer: every event of the new shape goes to the DLQ until we add a schema version; nothing is lost, but bronze gets nothing either until then. Extractor: files of one table end up with different columns, and silver must read both |
| Duplicate after a restart | Accepted, removed in silver | All three paths are at least once: data is written before the cursor or offset moves | Airbyte reads the last row of each table again at every sync (`>=` cursor). The extractor rewrites the same file on a same-day rerun, but duplicates under a new `ingest_date` on another day. The consumer writes a batch again if it crashed before its commit. Silver deduplicates on the key (`order_id`, `event_id`, the id with `_airbyte_extracted_at`) |
| Credential expires | **Not handled** (detected only) | Nothing renews them | Wrong database password: the extractor retries 5 times, then exit code 1. Google credentials expired or revoked: the scripts stop on an authentication error before any cursor or offset moves, so nothing is lost, but nothing lands until someone logs in again (`gcloud auth application-default login`). Deactivated HMAC key: the Airbyte sync fails |
| Consumer down longer than Kafka keeps events | **Not handled** | Nothing | The topic keeps a week or 256 MB per partition. Older events are deleted by Kafka before we read them: lost for good, and nothing says so |
| Too many small files | **Not handled** | Nothing | The consumer writes a file every 30 s, about 120 an hour. ADR-0002 measured that object count, not bytes, makes bronze slow and costly. Fix when it matters: a longer `BATCH_SECONDS`, or a daily compaction |

## What went wrong for real

- **First Airbyte load, 2026-10-27, three attempts.** It ran out of memory on the laptop; then `bronze/` was deleted by mistake and restored from the bucket's soft delete; then Airbyte kept its cursors although the files were gone, so it would only have copied new rows. Fixed by resetting the streams. Lesson: a cursor and the data it describes must be reset together.
- **Text cursors.** In Airbyte, `c_id` (`customer`) and `p_id` (`product`) are strings, compared as text: `"9"` sorts after `"10"`, so a new id that sorts lower than the last one is skipped. Not handled; it does not bite today only because new ids happen to sort higher.
- **Schema too lax on its first version.** Testing it on broken events before use, an event without `event_type` was refused for the wrong reason (`'p_id' is a required property`): an `if` on a missing field counts as true. Fixed by requiring `event_type` in each `if`.

## Credentials

| Credential | Where it lives | Who can read it | How to revoke |
|---|---|---|---|
| PostgreSQL password (`DATABASE_URL`) | `.env` on the laptop that runs the scripts; Airbyte's own database (local `abctl`) | Whoever uses that laptop account; anyone with the Airbyte UI | Change it in PostgreSQL (`ALTER ROLE … PASSWORD`) |
| Google credentials of the scripts | Application Default Credentials of a user account, `~/.config/gcloud/application_default_credentials.json` | That laptop account | `gcloud auth application-default revoke` |
| HMAC key used by Airbyte for the bucket | Airbyte's own database | Anyone with the Airbyte UI | `gcloud storage hmac update <access id> --deactivate`, then `gcloud storage hmac delete <access id>` |
| Kafka | None: the local broker is plaintext, without authentication | Anyone on the laptop | n/a |

None of them is in the repository: `.env` is ignored (`git check-ignore -v .env` → `.gitignore:2`), and on 2026-10-30 `git grep` over the tracked files and `git log -- .env` found no password, key or `.env` in the history.

Weak points we know of: the scripts connect as `postgres`, a superuser, where a read-only role would do; and the Google credentials belong to a person, not a service account, because the organisation policy blocks service account keys. Both are for step 10.
