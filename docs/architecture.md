# Architecture

> Update this page at the end of every lesson. It is the diagram you present at
> the oral defence.

## Context

Albert's Marketplace is a European beauty marketplace whose web shop runs on one
PostgreSQL database, which the analysts also query directly. Its reports
disagree on revenue, it keeps no history, and its saved cards and passwords sit
in the tables the analysts read. The analysts need reports they can trust, and
the ML team needs units sold per product, per country, per day, refreshed
daily. The platform must take the analytical load off the shop's database,
keep every raw extract, and never copy the secrets out of the source.

## Architecture

Solid lines exist today; dashed lines are planned.

```mermaid
flowchart LR
  subgraph sources[Sources]
    export[/Company export<br/>release v1.0.0, 27 CSV/]
    pg[(PostgreSQL<br/>web shop)]
    kafka[[Kafka<br/>clickstream]]
  end

  subgraph gcs["Cloud Storage: gs://data-engineering-i2-toes-futcn, europe-west1"]
    bronze[("Bronze, Parquet zstd<br/>bronze/TABLE/ingest_date=…: step 2 export<br/>bronze/postgres/TABLE/ingest_date=…: Airbyte<br/>bronze/extract/orders/ingest_date=…: extractor<br/>bronze/clickstream/emitted_date=…: consumer<br/>Nearline at 30 d, Coldline 90 d, Archive 365 d")]
    dlq[("bronze/_dlq/clickstream/<br/>rejected events, JSON Lines")]
    state[("_state/extract_orders.json<br/>extractor cursor")]
  end

  subgraph bq["BigQuery, project data-engineering-i2, europe-west1"]
    ext[("toes_bronze<br/>external tables over the bucket")]
    wh[("toes_warehouse<br/>native tables, orders_p and order_items_p by month<br/>mv_daily_demand, mv_monthly_demand<br/>queries capped at 1 GiB")]
    silver[(Silver<br/>cleaned, deduplicated)]
    gold[(Gold<br/>answer tables)]
  end

  export -- "export_to_bronze.py<br/>customer and payment_details left out" --> bronze
  pg -- "Airbyte, daily, incremental on id<br/>9 tables, pwd, card_no, cvv deselected" --> bronze
  pg -- "extract_orders.py, incremental on order_id<br/>retries 1, 2, 4, 8 s" --> bronze
  kafka -- "consume_clickstream.py, continuous<br/>JSON Schema, at least once" --> bronze
  kafka -- "invalid events" --> dlq
  bronze --> ext --> wh
  wh -. "L05, dbt" .-> silver -.-> gold
  gold -.-> analysts[Analysts and reports]
  gold -.-> ml[ML team: daily demand]

  access{{"Read and write: every owner and editor<br/>of project data-engineering-i2"}} --- bronze
```

The two-tier platform is [ADR-0001](adr/0001-target-architecture.md); the
bronze layout is [ADR-0002](adr/0002-bronze-layout.md); the ingestion modes are
[ADR-0003](adr/0003-ingestion-modes.md), and what each path does when it fails
is in [ingestion-failure-modes.md](ingestion-failure-modes.md). Who can read the
bucket, and why that is too many people, is in [infra/iam.md](../infra/iam.md).

## Layers

| Layer | What lands here | What it guarantees | Who reads it |
|---|---|---|---|
| Bronze | Raw extracts of the shop's tables and the clickstream events, unchanged, as zstd Parquet in `gs://data-engineering-i2-toes-futcn`, one partition per load | Nothing that arrived is lost, and nothing is changed: every value is the string the source wrote, and any later layer can be rebuilt from it. No credentials or card data | The pipelines only (today, every editor of the project: see [infra/iam.md](../infra/iam.md)) |
| Silver | Cleaned tables in BigQuery: typed, one row per business entity, duplicated orders resolved, no secrets | One agreed version of each fact | Data engineers, analysts exploring |
| Gold | Answer tables in BigQuery, such as daily demand per product and country | Answers one named question, with a declared grain and tests | Analysts, reports, the ML team |

## Decisions

| ADR | Decision | Status |
|---|---|---|
| [0001](adr/0001-target-architecture.md) | Two-tier: raw files in Cloud Storage, modelled layers in BigQuery | Accepted |
| [0002](adr/0002-bronze-layout.md) | Bronze as zstd Parquet, all strings, partitioned by ingest date; no secrets landed | Accepted |
| [0003](adr/0003-ingestion-modes.md) | Database by integer id cursor, clickstream by consumer group partitioned on `emitted_at`; all at least once | Accepted |
| [0004](adr/0004-warehouse-pricing.md) | BigQuery on demand, every query capped at 1 GiB | Accepted |
| [0005](adr/0005-materialisations.md) | dbt: views in staging, tables for the intermediate model and gold, nothing incremental yet | Accepted |

## Change log

| Lesson | What changed |
|---|---|
| L01 | First version |
| L02 | The bronze bucket exists: its name, region, layout, lifecycle and access are on the diagram. Planned parts are dashed |
| L03 | Three paths write into bronze without a person: Airbyte and the extractor from PostgreSQL, the consumer from Kafka, with its dead letter queue |
| L04 | Bronze is queryable: external tables in `toes_bronze`, the working set native and tuned in `toes_warehouse`, a cap on every query ([warehouse-tuning.md](warehouse-tuning.md)) |
