# Progress

Where each project step stands, checked against its "Done when" list. Updated at the end of every work session. The plan with dates and owners is in [roadmap.md](roadmap.md) and the GitHub Project.

Last update: 2026-10-26.

| Step | Status |
|---|---|
| 1 · Start the platform | Not done: the documents are written; invitations, mail, reviewed PR and commits missing |
| 2 · Bronze layer | Not done: every deliverable exists and was checked; reviewed PR and commits missing |
| 3 · Ingestion | Not started |
| 4 · Warehouse | Started: tables exist in BigQuery, nothing documented, external tables read a personal bucket |
| 5 · dbt and the medallion | Not started |
| 6 · Packaged jobs | Not started |
| 7 · Orchestration | Not started |
| 8 · Infrastructure as code | Not started |
| 9 · FinOps | Not started |
| 10 · Security and governance | Not started |
| 11 · Ready to defend | Not started |

Two rules apply to every step and are tracked here, not as deliverables: the work reaches `main` through a pull request reviewed by another member, and every member pushes at least one commit.

## Step 1 · Start the platform

**Status: not done.**

Done:

- **Team table** in `README.md`: names and GitHub handles (Côme's handle still missing, on purpose: it is his first commit).
- **Data flows** in `docs/data-flows.md`: one row per flow (source, data, consumer, frequency, format), and the three questions answered under the matrix.
- **ADR-0001** in `docs/adr/0001-target-architecture.md`: two-tier platform (raw files in Cloud Storage, modelled layers in BigQuery), the four options, six criteria scored, consequences.
- **Architecture** in `docs/architecture.md`: context, Mermaid diagram, bronze/silver/gold table with what each layer guarantees.
- **Star schema sketch** in `docs/model/star-daily-demand.md`: grain "one row per product, per country, per day", dimensions, facts.
- **Repository**: private, owned by fefelbrn, named `de-M2-toes`.

These were written on 2026-10-20 and 21 in the first group repo, then moved here on 2026-10-26 because that repo was public, had issues disabled and we had no admin rights on it.

To do:

- [ ] Rename to `de-m2-toes`: the brief asks for lower case. Before the mail, never after.
- [ ] Invitations accepted by Nicolas, Côme and the teacher (Charlestng). Thomas and Ugo have accepted. Invitations expire after seven days.
- [ ] Mail to charlestanguypro@gmail.com, subject `MSA-DAT09-02 | L01-REPO | <cohort> | <group>`, with the repo address and the five names.
- [ ] Côme adds his handle to the README through a pull request, reviewed and merged by another member.
- [ ] Every member has pushed at least one commit: today only fefelbrn has.

## Step 2 · Bronze layer

**Status: not done.** All six deliverables exist; only the two group rules are missing.

Done:

- **Bronze** in `gs://data-engineering-i2-toes-futcn`, europe-west1: 25 tables, one zstd Parquet file each under `bronze/<table>/ingest_date=2026-10-20/`, 51.56 MiB. Written by `ingestion/batch/export_to_bronze.py`, which keeps every value as the string the export wrote. `customer` and `payment_details` are left out because they hold passwords and card numbers (ADR-0002).
- **ADR-0002** in `docs/adr/0002-bronze-layout.md`: partition key, format and codec, argued from our exercise 1 measurements.
- **Data dictionary v1** in `docs/data-dictionary.md`: every column with type, meaning and personal-data flag.
- **Lifecycle and access** in `infra/lifecycle.json` and `infra/iam.md`: Nearline at 30 days, Coldline at 90, Archive at 365; the six default bindings and why they are too wide.
- **Costs** in `docs/costs.md`: monthly cost from published prices, with the date they were read.
- **Diagram** in `docs/architecture.md` shows the bucket, its region, its layout and who can read it.
- **Checked on 2026-10-26** with `gcloud storage buckets describe` and `get-iam-policy`: the bucket matches both files.

To do:

- [ ] Pull request `dev` → `main`, reviewed by another member (closes #41 and #43).
- [ ] Every member has pushed at least one commit.

## Step 3 · Ingestion

**Status: not started** in the group platform. The exercises were done in personal resources (`gs://data-engineering-i2-feliz`), which do not count.

To do:

- [ ] Connector PostgreSQL → bronze: the seven streams (orders, order_items, review, product_reviews, product, customer_shipping, shipping_details), `pwd`, `card_no` and `cvv` deselected, evidence in `ingestion/`.
- [ ] `ingestion/extract_<table>.py`: incremental with a cursor that survives a restart, credentials from the environment, retries with a growing delay.
- [ ] `ingestion/consume_clickstream.py` writing partitioned Parquet into the group bucket, delivery guarantee in the docstring.
- [ ] `ingestion/clickstream.schema.json`, enforced by the consumer.
- [ ] Dead letter queue in `bronze/_dlq/`, tested with a broken event.
- [ ] `docs/ingestion-failure-modes.md`, with where credentials live and how to revoke keys.
- [ ] `docs/adr/0003-ingestion-modes.md`.
- [ ] Data dictionary extended to the clickstream and the connector's extra columns.
- [ ] Diagram: three arrows into bronze.

Needed to start: how we reach the course PostgreSQL, and the Kafka bootstrap servers and topic.

## Step 4 · Warehouse

**Status: started.** BigQuery has the work, the repository has none of it.

Done, in dataset `toes_ugo_feliz_thomas_warehouse` (europe-west1):

- Native tables: `orders`, `order_items`, `product`, `review`, `product_reviews`, `customer_shipping`, `shipping_details`.
- Tuned variants: `orders_p`, `order_items_p` and `order_items_pd` (partitioned), `order_items_pc` and `product_c` (clustered).
- Materialised views `mv_daily_demand` and `mv_weekly_demand`.

To do:

- [ ] Point the eight `ext_*` tables at the group bucket: today they read `gs://data-engineering-i2-feliz` (for example `ext_orders` reads `fallback/orders.csv`).
- [ ] `warehouse/`: the DDL and the materialised view as SQL files.
- [ ] `docs/warehouse-tuning.md`: tables loaded and left external, before/after bytes processed with cache off, collapse ratio, three costed queries, `maximum_bytes_billed` and its error message.
- [ ] `docs/adr/0004-warehouse-pricing.md`.
- [ ] `docs/runbooks/slow-query.md`.

## Steps 5 to 11

**Status: not started.** The list of deliverables for each is in [roadmap.md](roadmap.md).
