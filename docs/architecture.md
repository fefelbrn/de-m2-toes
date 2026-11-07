# Architecture

> Update this page at the end of every lesson. It is the diagram you present at
> the oral defence.

## Context

Albert's Marketplace is a European beauty marketplace whose web shop runs on one
PostgreSQL database, which the analysts also query directly. Their reports
disagree on revenue because the source duplicates orders, the database keeps no
history, and saved cards and passwords sit in the tables they read. The analysts
need one trusted version of the figures, and the ML team needs units sold per
product, per country, per day, refreshed daily. The platform takes that load off
the shop's database, keeps every raw extract, and serves both from tested tables
that hold no personal column.

## Architecture

What runs on 2026-11-07, at the end of lesson 10. Every box exists; nothing is
planned any more.

```mermaid
flowchart LR
  subgraph sources[Sources]
    export[/Company export<br/>release v1.0.0, 27 CSV/]
    pg[(PostgreSQL<br/>web shop)]
    kafka[[Kafka<br/>clickstream]]
  end

  subgraph jobs["Ingestion: image toes-ingestion (tag = commit)"]
    exp[export_to_bronze.py<br/>once, step 2]
    ab[Airbyte<br/>9 tables, incremental on id<br/>pwd, card_no, cvv deselected]
    ex[extract_orders.py<br/>cursor on order_id]
    ed[extract_day.py<br/>one shop day per run]
    cc[consume_clickstream.py<br/>JSON Schema, at least once]
  end

  subgraph gcs["Cloud Storage: gs://data-engineering-i2-toes-futcn, europe-west1"]
    bronze[("Bronze, Parquet zstd, unchanged<br/>bronze/TABLE/ingest_date=…: export<br/>bronze/postgres/…: Airbyte<br/>bronze/extract/, bronze/extract_day/: our extractors<br/>bronze/clickstream/emitted_date=…: consumer<br/>Nearline 30 d, Coldline 90 d, Archive 365 d")]
    dlq[("bronze/_dlq/clickstream/<br/>rejected events")]
  end

  subgraph bq["BigQuery, data-engineering-i2, europe-west1, queries capped at 1 GiB"]
    ext[("toes_bronze<br/>external tables over the bucket")]
    silver[("toes_silver<br/>8 staging views: typed, one row per key<br/>int_order_lines: source's copied orders removed")]
    gold[("toes_gold<br/>fct_order_items, fct_daily_demand,<br/>dim_product, dim_country, dim_date<br/>no personal column")]
    wh[("toes_warehouse<br/>step 4: tuned copies, materialised views<br/>2 policy-tagged columns")]
  end

  subgraph orch["Airflow on a laptop, localhost:8088"]
    dag{{"toes_daily, @daily<br/>extract_orders, extract_order_items → dbt_build<br/>retries, one run at a time"}}
  end

  export --> exp --> bronze
  pg --> ab --> bronze
  pg --> ex --> bronze
  pg --> ed --> bronze
  kafka --> cc --> bronze
  cc -- "invalid events" --> dlq
  bronze --> ext
  ext -- "dbt build, image toes-dbt<br/>each model tested as it is built:<br/>a failed test skips everything downstream" --> silver --> gold
  ext --> wh
  dag -. "starts" .-> ed
  dag -. "starts" .-> silver
  dag -. "last failure: GitHub issue" .-> oncall[Person on call]
  gold --> analysts[Analysts and reports]
  gold --> ml[ML team: daily demand]

  tf[["Terraform, infra/terraform/<br/>bucket, 4 datasets, 25 access grants,<br/>taxonomy and policy tags, labels<br/>state in gs://data-engineering-i2-toes-tfstate"]] -. "declares" .-> gcs
  tf -. "declares" .-> bq
  reg[("Artifact Registry dataeng<br/>toes-ingestion, toes-dbt")] -. "images" .-> dag
  access{{"Every owner and editor of the class project<br/>can still read and write: see governance.md"}} --- bronze
```

Where each piece is decided: two tiers [ADR-0001](adr/0001-target-architecture.md);
bronze layout [ADR-0002](adr/0002-bronze-layout.md); ingestion modes
[ADR-0003](adr/0003-ingestion-modes.md), with what each path does when it fails in
[ingestion-failure-modes.md](ingestion-failure-modes.md); pricing and the cap
[ADR-0004](adr/0004-warehouse-pricing.md); dbt materialisations
[ADR-0005](adr/0005-materialisations.md); images
[ADR-0006](adr/0006-image-tags.md); safe reruns
[ADR-0007](adr/0007-idempotency.md) and [orchestration.md](orchestration.md);
Terraform state [ADR-0008](adr/0008-remote-state.md) and [infra.md](infra.md);
cost attribution [ADR-0009](adr/0009-cost-attribution.md) and
[costs.md](costs.md); access by column class
[ADR-0010](adr/0010-data-classification.md) and [governance.md](governance.md).

## Layers

| Layer | What lands here | What it guarantees | Who reads it |
|---|---|---|---|
| Bronze | Every raw extract of the shop's tables and every clickstream event, unchanged, as zstd Parquet in `gs://data-engineering-i2-toes-futcn`: the step 2 export, Airbyte, our two extractors, the Kafka consumer, and rejected events in `_dlq/` | Nothing that arrived is lost and nothing is changed on arrival; any later layer can be rebuilt from it. The one exception is an erasure request ([runbooks/erasure.md](runbooks/erasure.md)). Passwords, card numbers and CVVs are not landed; Airbyte did land card expiry dates and billing addresses (found in step 10, [governance.md](governance.md#files-no-table-reads)) | The pipelines and the five of us; in practice every editor of the class project |
| Silver | `toes_silver`, built by dbt: one staging view per source (typed, renamed, one row per key, contact columns dropped) and `int_order_lines`, one row per order line with the source's copied orders removed and the buyer's country added | One agreed version of each fact: every `not_null` and `unique` check of each model runs on every build, and a failure stops what depends on it | The five of us; holds pseudonymous ids (`buyer_id`), so not analysts |
| Gold | `toes_gold`, built by dbt: `fct_order_items` (one row per order line), `fct_daily_demand` (one row per day, product and country) and their dimensions `dim_product`, `dim_country`, `dim_date` | Answers one named question at a declared, tested grain; rebuilt only when every upstream test passed; **holds no personal column** | Analysts, reports, the ML team |

## Decisions

| ADR | Decision | Status |
|---|---|---|
| [0001](adr/0001-target-architecture.md) | Two-tier: raw files in Cloud Storage, modelled layers in BigQuery | Accepted |
| [0002](adr/0002-bronze-layout.md) | Bronze as zstd Parquet, all strings, partitioned by ingest date | Accepted |
| [0003](adr/0003-ingestion-modes.md) | Database by integer id cursor, clickstream by consumer group partitioned on `emitted_at`; all at least once | Accepted |
| [0004](adr/0004-warehouse-pricing.md) | BigQuery on demand, every query capped at 1 GiB | Accepted |
| [0005](adr/0005-materialisations.md) | dbt: views in staging, tables for the intermediate model and gold, nothing incremental yet | Accepted |
| [0006](adr/0006-image-tags.md) | Images tagged with their commit, in the class registry; keep the running tag and the one before | Accepted (retention not enforceable) |
| [0007](adr/0007-idempotency.md) | Reruns replace, never append: one file per shop day, key dedup in staging, full rebuilds above | Accepted |
| [0008](adr/0008-remote-state.md) | Terraform state in our own versioned bucket, made by hand | Accepted |
| [0009](adr/0009-cost-attribution.md) | Spend attributed by labels set through Terraform | Accepted |
| [0010](adr/0010-data-classification.md) | Access by column class with policy tags; gold free of personal columns | Accepted |

## Change log

| Lesson | What changed |
|---|---|
| L01 | First version |
| L02 | The bronze bucket exists: its name, region, layout, lifecycle and access are on the diagram. Planned parts are dashed |
| L03 | Three paths write into bronze without a person: Airbyte and the extractor from PostgreSQL, the consumer from Kafka, with its dead letter queue |
| L04 | Bronze is queryable: external tables in `toes_bronze`, the working set native and tuned in `toes_warehouse`, a cap on every query ([warehouse-tuning.md](warehouse-tuning.md)) |
| L05 | Silver and gold exist, built by dbt from `toes_bronze` with their tests; no longer dashed |
| L06 | Every job is an image, `toes-ingestion` and `toes-dbt`, tagged with its commit in Artifact Registry |
| L07 | Airflow runs `toes_daily` every day: `extract_day.py` for one shop day, then `dbt build` as the quality gate; failures open a GitHub issue |
| L08 | The bucket, the datasets and our access grants are declared in Terraform, state in its own bucket |
| L09 | Every resource carries the labels `team`, `environment`, `layer`, `managed_by` |
| L10 | Columns classified; two policy-tagged; gold confirmed free of personal columns; the bronze files no table reads added to the picture |
