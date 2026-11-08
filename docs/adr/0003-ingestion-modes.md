# ADR-0003: Ingest the database by id cursor and the clickstream as a stream, all at least once

- **Status:** accepted
- **Date:** 2026-10-30
- **Author:** Féliz Luberne
- **Co-authors:** Nicolas Gilhodes, Ugo Zanchi
- **Lesson:** L03

## Context

Bronze must fill itself without a person in the loop, from two sources:

- **The shop's PostgreSQL 17** (`marketplace`): 25 tables, `orders` at 223,424 rows on 2026-10-29. No table has an `updated_at` column; the primary keys are integer identities, except `c_id` and `p_id`, which are strings. The database runs with `wal_level=logical`, so change data capture is possible.
- **The clickstream**: JSON events on the Kafka topic `clickstream` (3 partitions, kept a week or 256 MB per partition), three types (`product_viewed`, `added_to_cart`, `order_placed`), each with `schema_version`, `event_id`, `event_time` (simulated clock) and `emitted_at` (real time).

Airbyte runs on a laptop (`abctl`), so it stops whenever the laptop sleeps.

**Our own measurements:**

| Measurement | Result |
|---|---|
| Airbyte first full load, 9 streams (2026-10-27) | every table equal to `count(*)` in PostgreSQL (e.g. `orders` 223,424, `order_items` 409,973); three attempts needed (out of memory, `bronze/` deleted and restored, stale cursors) |
| Airbyte later syncs | one row per table read again at every sync: the cursor filter is `>=` |
| Extractor, `orders` (2026-10-29) | first run 223,424 rows in one 4.78 MiB file; rerun 0 rows; 2 inserted orders → 2 rows; database down → gave up after 17 s, exit code 1 |
| Clickstream (2026-10-30) | `event_time` 2026-09-17 against `emitted_at` 2026-10-26 on the same event: the simulated clock is about 40 days behind; backlog read in batches of 5,000; restart resumed from the committed offsets; 2 broken events in the DLQ, flow kept going |
| Updates the cursor misses | `product.stock` changes with every order; no id changes, so neither cursor path sees it |

## Options considered

| Source | Option | For | Against |
|---|---|---|---|
| PostgreSQL | Full refresh every day | Sees updates and deletes; simplest | Copies every table every day (51.6 MiB a day for the step 2 export), history only as daily snapshots |
| PostgreSQL | **Incremental append on the integer id** (Airbyte, and our extractor for `orders`) | Only new rows travel; restartable from a stored cursor; nothing to keep alive at the source | Misses updates and deletes; text ids (`c_id`, `p_id`) compare as text |
| PostgreSQL | Change data capture from a replication slot (rejected) | Sees inserts, updates and deletes, in order | The slot keeps WAL while the reader is away: with Airbyte on a sleeping laptop, PostgreSQL drops the slot at 512 MB (`max_slot_wal_keep_size`) and we must reload everything. More to run and to explain than our tables need today |
| Clickstream | **Consumer group, commit after the write (at least once)** | Nothing lost on a crash; duplicates carry `event_id` | Duplicates to remove in silver |
| Clickstream | Commit before the write (at most once) | No duplicate | A crash between the two loses a batch for good, and Kafka deletes it after a week |
| Clickstream | Partition by `event_time` | Matches the business date | The simulated clock is 40 days behind: today's events would land in September partitions, and no partition would ever be finished |

## Criteria

- **No loss:** everything that arrives must reach bronze, even after a crash. This rules out at most once.
- **Restart without a person:** each path keeps its position (Airbyte's state, `_state/extract_orders.json` in the bucket, Kafka's committed offsets) and resumes from it.
- **What the tables need today:** the facts we model (orders, order items, reviews) are inserted, not updated. Updates matter for `product.stock` only.
- **Running cost:** a laptop-hosted connector must survive being stopped; a replication slot does not.

## Decision

The database comes in by **incremental append on the integer id**: Airbyte for nine tables, our extractor for `orders`. The clickstream comes in through a **Kafka consumer group that commits its offsets after writing**, partitioned by **`emitted_at`**, with a JSON Schema check and a dead letter queue. Every path is **at least once**; silver deduplicates.

This departs from [ADR-0002](0002-bronze-layout.md) in two points, without replacing it: files from the database and the stream keep the source's types (PostgreSQL and JSON already carry them, so nothing is inferred), and the clickstream partition is `emitted_date=` rather than `dt=`.

## Consequences

- **Easier:** any path can be killed and restarted; a broken event no longer stops the stream and can be found in `bronze/_dlq/`; a day of clickstream is final once it is over.
- **Harder:** silver must deduplicate every source and read three bronze shapes (export strings, Airbyte columns, extractor and consumer types; see the [data dictionary](../data-dictionary.md)). Updates and deletes in the database are invisible.
- **Watch:** Kafka retention (a consumer down for a week loses events); the number of small clickstream files (one every 30 s); the text cursors on `customer` and `product`.
- **What would force a change:** a model that needs current values of updated rows (stock, prices) or deletions (erasure requests in step 10) would push us to change data capture, run on a machine that stays up.
