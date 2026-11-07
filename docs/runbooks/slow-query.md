# Runbook: a query got slow

Issue 4.3 (#50). A query on `data-engineering-i2.toes_warehouse` that used to take seconds now takes minutes. Do the steps in order: the cheapest and most likely come first. Each one says what it rules out. Stop at the first step that explains it.

You need: the slow query's **job ID** (BigQuery console → **Personal history** or **Project history** at the bottom of the editor, click the run) and, if you can find it, the job ID of a run from when it was fast.

## 1 · Was it ever that fast? (1 minute)

Open the **fast** run's job → **Job information**. Look at **Bytes processed**.

- **0 B, or "cached"**: the fast run came from the query cache. It never really took two seconds. Rerun the query with the cache off (**More → Query settings → untick "Use cached results"**) to get the real baseline. If that is also slow, **nothing is wrong**: stop here.
- **Real bytes**: the comparison is fair. Go on.

Rules out: comparing against a cached result, which is most "it got slower" reports.

## 2 · Did the bytes processed jump? (2 minutes)

Compare **Bytes processed** between the fast run and the slow one (Job information tab of each).

- **Jumped by 10x or more:** the query lost its partition filter. Open the SQL and find the filter on `order_date`:
  - gone (someone removed the `WHERE`), or
  - now wraps the column in something BigQuery cannot invert: `WHERE FORMAT_DATE('%Y-%m', order_date) = '2026-08'`, `WHERE CAST(order_date AS STRING) LIKE '2026-08%'`, a filter on a column of another table through a join.
  - **Fix:** filter the column itself, `WHERE order_date BETWEEN '2026-08-01' AND '2026-08-31'`. Check with the validator (top right of the editor: "This query will process X") before running. Stop.
- **Same bytes:** the query reads the same data. Go on.

Rules in or out: the lost partition filter, the most common and the cheapest to fix.

## 3 · Did the table outgrow its partitions? (3 minutes)

Run, cache off:

```sql
SELECT table_name, COUNT(*) AS partitions, SUM(total_rows) AS total_rows,
       ROUND(AVG(total_logical_bytes) / 1e6, 1) AS avg_partition_mb
FROM `data-engineering-i2.toes_warehouse.INFORMATION_SCHEMA.PARTITIONS`
WHERE table_name IN ('order_items_p', 'orders_p')
GROUP BY table_name;
```

On 2026-10-30, `order_items_p` had 37 partitions of about 1.3 MB.

- **Partition count far up** (hundreds or more) **with small partitions** (well under 10 MB): someone rebuilt the table with a finer grain (by day), so the query opens many small blocks. Rebuild by month ([warehouse/03_tuned.sql](../../warehouse/03_tuned.sql)).
- **Partitions much bigger** (gigabytes each): the data grew past what a monthly grain suits. Move `order_items_p` to daily partitions. Tell the group: it changes [ADR-0004](../adr/0004-warehouse-pricing.md)'s numbers.
- **About the same:** go on.

Rules in or out: a grain that no longer matches the data's size.

## 4 · Did the data change shape? (2 minutes)

Open the slow job → **Execution details**. The first stage (`S00: Input`) shows **Records read**; the last one shows **Records written**. Compare both with the fast run.

- **Rows in far up for the same query:** more data arrived than expected, often a duplicated load (an Airbyte stream reset reloads a whole table; see [ingestion-failure-modes.md](../ingestion-failure-modes.md)). Check with `SELECT ingest_date, COUNT(*) FROM toes_warehouse.order_items_p GROUP BY 1`.
- **Rows out far up for the same rows in:** a join now multiplies rows. A key that used to be unique is not any more (an order read twice by Airbyte joins its lines twice). Find the duplicated key with `GROUP BY key HAVING COUNT(*) > 1`.
- **Same counts:** go on.

Rules in or out: a duplicated load, a join that fans out.

## 5 · Does one stage dominate? (3 minutes)

Still in **Execution details**, read the bar chart: each stage shows its time.

- **One stage far longer than its neighbours** (several times): click it. Its steps say what it does (`JOIN`, `AGGREGATE`, `SORT`).
  - A `JOIN` stage: join on the key the tables are clustered by (`p_id` for `order_items_p`) and filter both sides before the join.
  - A `SORT` stage: an `ORDER BY` without a `LIMIT` on a large result. Add a `LIMIT`, or drop the sort.
- **Times spread evenly:** go to step 7.

## 6 · Is that stage skewed? (2 minutes)

In the dominating stage, compare **Max** with **Avg** for **Compute** time.

- **Max several times Avg:** one worker got most of the rows: skew. Usually a join or `GROUP BY` key with one huge value, such as a `NULL` `buyer_id` or a default `p_id`. Count rows per key value; filter out or handle the heavy value separately.
- **Max close to Avg:** no skew. Go on.

## 7 · Stop and escalate

You reached this step after about 15 minutes, and none of the above explains it. Do not keep trying rewrites at random: each run costs money and adds noise to the history.

Post in the group channel, with:

- the two job IDs (fast and slow), their bytes processed and their durations;
- what steps 1 to 6 showed.

Then check the [Google Cloud status page](https://status.cloud.google.com/) for BigQuery in europe-west1: a regional slowdown fits "same bytes, same rows, no dominant stage, everything slower".

## What each check reveals

| What is actually wrong | Step that gives it away |
|---|---|
| Nothing: the fast run was cached | 1 · 0 bytes on the fast run |
| The query lost its partition filter | 2 · bytes processed jumped |
| The table grew past what the grain suits | 3 · partition count or average partition size moved |
| The data changed shape | 4 · rows in or rows out moved for the same query |
| One stage dominates | 5 · its time far above its neighbours |
| Skew | 6 · slowest worker far above the average |
