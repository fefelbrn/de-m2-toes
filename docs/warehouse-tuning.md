# Warehouse tuning

Issues 4.1 (#48) and 4.2 (#49). BigQuery project `data-engineering-i2`, location europe-west1. Measured on 2026-10-30. The SQL is in [warehouse/](../warehouse/README.md).

**How every number was measured.** [`warehouse/measure.sh`](../warehouse/measure.sh) runs a query with `--nouse_cache` (cache off, so a repeat never reports 0 bytes) and reads the job's statistics. We compare **bytes processed**, not bytes billed: BigQuery bills at least 10 MiB per table read, so almost every billed figure here is 10 or 20 MiB whatever the query does. Cost is bytes processed at $7.50 per TiB, the on-demand price for europe-west1.

## 1 · What is loaded, and what stays external

Two datasets of the project, separate from the ones used in class exercises:

- `toes_bronze`: external tables over the Airbyte files, `gs://data-engineering-i2-toes-futcn/bronze/postgres/<table>/`, with `ingest_date` as a column; plus `clickstream`.
- `toes_warehouse`: native tables, copied from `toes_bronze` as they are (no cleaning: that is step 5).

| Table | Rows | Size | Where | Why |
|---|---|---|---|---|
| `orders` | 223,426 | 27.7 MB | **Native** | Filtered by date in every demand and revenue question |
| `order_items` | 409,975 | 46.7 MB | **Native**, with the order's `order_date` added | The fact table of daily demand; it has no date of its own |
| `product` | 42,860 | 18.0 MB | **Native** | Joined for categories and prices |
| `review` | 111,323 | 35.6 MB | **Native** | Ratings per product |
| `product_reviews` | 111,323 | 10.0 MB | **Native** | The only link between a review and its product |
| `customer_shipping`, `shipping_details` | 200,001 each | | External | Dimensions for step 5 (country); read once per build, not filtered repeatedly |
| `clickstream` | grows every 30 s | | External | Raw events, appended continuously; a native copy would be stale within a minute. Modelled in step 5 |
| `customer`, `payment_details` | | | **Not even external** | Personal data, and no question here needs them |

`orders` has 223,426 rows against 223,424 in PostgreSQL: two later Airbyte syncs each read the last row again (`>=` cursor, see [ingestion-failure-modes.md](ingestion-failure-modes.md)). Kept as is; step 5 deduplicates.

**External against native, same question (Q1).** From bronze: 15,054,084 bytes, 610 ms. From the native table: 11,479,300 bytes, 149 ms. Native reads 1.3x fewer bytes and runs 4x faster, and only native tables can be partitioned and clustered.

## 2 · Partitioning and clustering

`orders_p` and `order_items_p` are partitioned by **month** of `order_date`: three years of orders give 37 partitions of about 1.3 MB of `order_items` each. By day there would be about 1,100 partitions of 40 KB, the over-partitioning we measured in [ADR-0002](adr/0002-bronze-layout.md).

| Table | Change | Query | Bytes before | Bytes after | Ratio |
|---|---|---|---|---|---|
| `order_items` | partition by month, cluster by `p_id` | Q1, daily demand in August 2026 | 11,479,300 | 277,004 | **41x** |
| `order_items` + `product` | partition by month (`order_items`), cluster by `category_id` (`product`) | Q2, revenue per category, Q2 2026 | 15,616,274 | 1,999,130 | **7.8x** |
| `product_reviews` | cluster by `p_id` | Q3, rating of one product | 4,007,628 | 4,007,628 | **1.0x** |
| `orders` | partition by month, cluster by `buyer_id` | none of our three queries reads it | | | not measured |

- **Q1, 41x:** one partition read out of 37, and the query only touches `order_date`, `p_id`, `qty`.
- **Q2, 7.8x and not more:** three partitions of `order_items` are read, but `product` is read whole for the join; its clustering on `category_id` cannot help, because the query groups by category, it does not filter on it.
- **Q3, 1.0x, bought nothing:** `product_reviews` is 10 MB. BigQuery stores a table this small in very few blocks, so clustering has nothing to skip. Clustering pays on tables of hundreds of MB and more; we keep `product_reviews_c` only as the evidence.
- **`orders_p`:** built for step 5's questions by buyer; none of today's three queries filters `orders`, so we report no number rather than an invented one.

## 3 · The materialised view for daily demand

[`warehouse/04_mv_daily_demand.sql`](../warehouse/04_mv_daily_demand.sql) builds `mv_daily_demand` (units per product per day) and, at a coarser grain, `mv_monthly_demand`. Collapse ratio, from [`05_collapse_ratio.sql`](../warehouse/05_collapse_ratio.sql):

| Grain | Order lines | Rows in the view | Lines per row |
|---|---|---|---|
| Product × day | 409,975 | 358,352 | **1.14** |
| Product × month | 409,975 | 165,950 | **2.47** |

At 1.14, the daily view stores nearly as many rows as the table it summarises: 42,860 products over 1,100 days, and most products sell at most once on a given day. And reading August through it **costs more**: Q1 on `mv_daily_demand` processed 10,033,856 bytes, against 277,004 on the partitioned `order_items_p` (36x more), because the view is not partitioned.

**Decision.** We keep `mv_daily_demand` built, because the ML team's grain is the day and the step asks for it, but nothing should query it: daily demand is served from `order_items_p`, and from the gold table in step 5. The monthly grain more than doubles the ratio (2.47); `mv_monthly_demand` is the one worth keeping for monthly reporting. If the daily view is still unused after step 5, we drop it.

## 4 · Three analytical queries, costed

| Query | SQL | Bytes untuned | Bytes tuned | Cost tuned | Ratio |
|---|---|---|---|---|---|
| Q1 · Daily demand per product, August 2026 (the ML team's input) | [q1_after.sql](../warehouse/queries/q1_after.sql) | 11,479,300 | 277,004 | $0.000002 | 41x |
| Q2 · Revenue per category, Q2 2026 (the report that disagrees today) | [q2_after.sql](../warehouse/queries/q2_after.sql) | 15,616,274 | 1,999,130 | $0.000014 | 7.8x |
| Q3 · Reviews and average rating of one product | [q3_after.sql](../warehouse/queries/q3_after.sql) | 4,007,628 | 4,007,628 | $0.000027 | 1.0x |

Every cost rounds to $0.0000. The ratio is what survives a change of scale: at a thousand times the data, Q1 would cost $0.08 untuned against $0.002 tuned.

## 5 · The cap: `maximum_bytes_billed`

**Where:** on every query we run from the command line, through [`warehouse/measure.sh`](../warehouse/measure.sh), which passes `--maximum_bytes_billed`. Default **1 GiB** (1,073,741,824 bytes): our largest query today processes 16 MB and is billed 20 MiB, so 1 GiB is 50 times above anything legitimate, and one GiB costs $0.007. A query that needs more is not a normal query here, and should be looked at before it runs.

Each member should also put the same default in `~/.bigqueryrc`, so a plain `bq query` is capped too (not checked for every member yet):

```
[query]
--maximum_bytes_billed=1073741824
```

**Not capped:** queries typed in the BigQuery console. The console has a per-query "Maximum bytes billed" field (More → Query settings) but no default; a project-wide custom quota ("Query usage per day") is the only ceiling for it, and setting it needs rights on the whole project, which the teaching team holds.

**Seen to trip**, on 2026-10-30, Q1 untuned with a 1 MB cap:

```
bash warehouse/measure.sh warehouse/queries/q1_before.sql 1000000
BigQuery error in query operation: Error processing job 'data-engineering-i2:measure_20261030_135212_2522':
Query exceeded limit for bytes billed: 1000000. 11534336 or higher required.
```

The query is refused before it runs, and nothing is billed. The message gives the figure it would have needed (11,534,336 bytes = 11 MiB).
