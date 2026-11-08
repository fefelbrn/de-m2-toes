# ADR-0004: Stay on on-demand pricing, capped per query

- **Status:** accepted
- **Date:** 2026-10-30
- **Author:** Féliz Luberne
- **Co-authors:** Côme Bonneviale, Nicolas Gilhodes
- **Lesson:** L04

## Context

BigQuery charges either **on demand**, per byte a query processes ($7.50 per TiB in europe-west1, first TiB of each month free), or by **capacity**, per slot-hour reserved, whatever the queries read.

**Our workload in numbers.** Measured on 2026-10-30 ([warehouse-tuning.md](../warehouse-tuning.md)), the rest estimated:

| Item | Figure | Source |
|---|---|---|
| Working set in native tables | 138 MB (5 tables) | measured |
| Typical analytical query, tuned | 0.3 to 4 MB processed, billed 10 to 20 MiB (the minimum) | measured, Q1 to Q3 |
| Full scan of the working set | about 140 MB | sum of table sizes |
| Analysts and reports | 3 people × 30 queries a day × 20 MiB billed = 1.8 GiB a day | estimated |
| Daily dbt build (step 5), reads every table once | about 0.2 GiB a day | estimated from the table sizes |
| Concentration in time | office hours, plus one nightly build | expected |
| **Total** | **about 2 GiB a day, 60 GiB a month = 0.06 TiB** | |

## Options considered

| Option | For | Against |
|---|---|---|
| **On demand** | Pay only for what is read; at 0.06 TiB a month we stay inside the free TiB: $0 | One careless query (a `SELECT *` without a partition filter on a large table) can bill without limit |
| Capacity (Standard edition, autoscaling slots) | Bill known in advance; a bad query is slow, not expensive | Pays for slots whether we query or not; far above our volume (see below) |
| Capacity with a 1- or 3-year commitment | Cheaper slot-hour | Commits money for years for a project that ends on 2026-11-10 |

## Crossover arithmetic

Slot price used: **$0.04 per slot-hour**, Standard edition pay-as-you-go, as listed on the BigQuery pricing page (US price, used as an order of magnitude; europe-west1 is close). To check before quoting: <https://cloud.google.com/bigquery/pricing>.

- A baseline of 100 slots for a month: 100 × 730 h × $0.04 = **$2,920 a month**.
- On demand costs the same when $7.50 × (TiB − 1) = $2,920, so at **390 TiB a month**.
- Even 50 slots only during office hours (50 × 8 h × 22 days × $0.04 = $352) only pays off above **48 TiB a month**.

We read 0.06 TiB a month: **6,500 times below** the first crossover, and inside the free tier.

## Criteria

- **Cost at our volume:** on demand is $0; capacity is at least a few hundred dollars a month.
- **Worst case:** on demand has no ceiling by itself, so it needs one we set ([warehouse-tuning.md §5](../warehouse-tuning.md)).
- **Commitment:** the project lasts until 2026-11-10; nothing should commit us beyond that.

## Decision

**On demand**, with `maximum_bytes_billed` at 1 GiB on every query run from the command line, and tuned tables (partitioned by month) for the questions asked repeatedly.

## Consequences

- **What it costs us:** the bill is unbounded in principle. A query typed in the console has no default cap, and only a project quota, which the teaching team holds, would stop it. One full scan of today's working set costs $0.001, so the real risk is a future table at terabyte scale, not today's.
- **What we must keep doing:** partition filters in every query on `order_items_p` and `orders_p`; the cap in `measure.sh` and in each member's `~/.bigqueryrc`.
- **What would change our mind, as numbers we can watch:**
  - **TiB processed per month above 40** (a tenth of the crossover): time to price slots seriously. Each member reads their own share with ``SELECT SUM(total_bytes_processed) / POW(1024, 4) FROM `region-europe-west1`.INFORMATION_SCHEMA.JOBS_BY_USER WHERE creation_time >= TIMESTAMP_TRUNC(CURRENT_TIMESTAMP(), MONTH)``; the project-wide view `JOBS` needs `bigquery.jobs.listAll`, which we do not have.
  - **Any single query above 1 GiB** that is legitimate: the cap must be raised on purpose, with this ADR updated, not worked around.
