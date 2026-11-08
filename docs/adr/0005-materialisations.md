# ADR-0005: Views in staging, tables from the joins up, no incremental model yet

- **Status:** accepted
- **Date:** 2026-11-02
- **Author:** Féliz Luberne
- **Co-authors:** Côme Bonneviale, Thomas Alaph
- **Lesson:** L05

## Context

The dbt project ([transform/](../../transform/README.md)) builds three layers in BigQuery, europe-west1:

- **Staging** (`toes_silver.stg_*`, 8 models): one per bronze source, over external tables on GCS. Deduplicate, rename, cast; no join.
- **Intermediate** (`toes_silver.int_order_lines`): the one model that joins: removes the source's copied orders (a self-join of 224,133 orders and a string per order) and adds the country.
- **Gold** (`toes_gold`): `fct_daily_demand` and three dimensions, read by analysts and the ML team.

Each model can be a **view** (only the SQL is stored; every read reruns it), a **table** (the result is stored; rebuilt by each `dbt build`), **incremental** (a table where each build only adds or updates the new rows) or **ephemeral** (no object in BigQuery; dbt pastes the SQL into the models that use it).

**Measured on 2026-11-02**, cache off. Bytes processed is the figure to compare: BigQuery bills at least 10 MiB per table read ([ADR-0004](0004-warehouse-pricing.md)).

| Same question: units per product, country and day, August 2026 | Bytes processed | Billed | Time |
|---|---|---|---|
| A · from `fct_daily_demand` (table, partitioned by month) | 179,737 | 10 MiB | 0.34 s |
| B · from `int_order_lines` (table, not partitioned) | 7,507,001 | 10 MiB | 0.18 s |
| C · from the staging views, the joins rerun (as if everything were a view) | 126,169,017 | 121 MiB | 1.95 s |

| Other measures | Figure |
|---|---|
| `dim_date` built while `int_order_lines` was a view (its min and max reran the copy search on bronze) | 173.6 MiB processed |
| `dim_date` built after `int_order_lines` became a table | 1.7 MB processed, 100x less |
| Building `int_order_lines` (once per build) | 129 MB processed |
| Building `fct_daily_demand` (full rebuild) | 9.2 MB processed, 3 s |
| Reading one staging view (`count(*)` on `stg_orders`) | 1.8 MB processed |
| Storage of every table we materialise (`int_order_lines`, gold, seed) | 40 MB: about $0.001 a month |

## Options considered

| Option | For | Against |
|---|---|---|
| Views everywhere | Always as fresh as bronze; nothing to rebuild; no storage | Every reader reruns the copy search: 126 MB for a one-month question (C), 700x the gold table (A). Partitioning is impossible on a view |
| Tables everywhere, staging included | Every read is cheap | Staging copies bronze for nothing: staging is read once per build, by the intermediate model and the tests. A table would be stale between builds where a view is not |
| **Views in staging, tables for the intermediate model and gold** | Each costly step (the joins, the aggregate) runs once per build, and readers pay the stored result; staging stays live on bronze | Gold is as old as the last `dbt build`; the build itself costs about 150 MB |
| Ephemeral `int_order_lines` | No extra object to explain | Its SQL is pasted into `dim_date` and the fact, so the copy search runs twice per build, and it cannot be queried to debug a rule. That is the 173.6 MiB we measured |
| Incremental `fct_daily_demand` (only days with new orders rebuilt) | Builds scale with new data, not history | Saves a few MB a day today. Needs a rule for late lines (Airbyte syncs a line after its order), for orders whose copy arrives later, and for re-running a day without counting it twice: the idempotency of step 7.2 |

## Criteria

- **Cost per read:** gold is what people query, many times a day; it must be the cheapest object. Tables win (A against C).
- **Cost per build:** paid once a day. About 150 MB today; acceptable under the 1 GiB cap.
- **Freshness:** the business asks for daily demand refreshed daily, so gold may be up to a day old. Staging has no reader of its own, so being live costs nothing.
- **Debuggable:** the copy rule and the country join must be queryable on their own, for acceptance tests AC1 and AC4 and for whoever fixes them. Rules out ephemeral.
- **Simple until it hurts:** a full rebuild is always right, whatever arrived late; incremental logic is not, until it is tested.

## Decision

**Staging as views; `int_order_lines`, the seed and every gold model as tables; the fact partitioned by month of `order_date` and clustered by `p_id`, `country`.** Nothing incremental: every build rebuilds the tables in full. Set once per folder in [`transform/dbt_project.yml`](../../transform/dbt_project.yml).

## Consequences

- **Easier:** a gold read costs what it reads (180 KB for a month of demand); a rule change is one model and one full rebuild; nothing to back-fill by hand.
- **Harder:** gold is a snapshot. Between builds, staging views show newer data than gold; until step 7 schedules `dbt build`, gold is as old as the last person who ran it. Tests run after a table is built, so a broken model is visible until it is fixed ([acceptance-criteria.md](../model/acceptance-criteria.md), "Seen to fail"); the quality gate of step 7.3 will publish only tested tables.
- **Watch, and the figure that would change the decision:**
  - **`int_order_lines` build above 1 minute or 10 GB processed** (129 MB today): make it incremental on `order_id`, the copy rule reading only new ids and their originals.
  - **Staging view read above 100 MB** (1.8 MB today): bronze has grown; make that staging model a table, or partition the external table.
  - **Gold read without a filter on `order_date`**: the partitioning is wasted; see the [slow-query runbook](../runbooks/slow-query.md).
