# Roadmap: Albert's Marketplace platform

Source of the GitHub Project, pushed with `scripts/push_roadmap.sh`. One row = one issue = one deliverable of a project step. Dates are YYYY-MM-DD. Who = GitHub handles, comma-separated, or `?`. Status = Todo | In Progress | Done. The defence is on 10 November.

## Milestones

| Milestone | Due |
|---|---|
| Step 1 · Start the platform | 2026-10-28 |
| Step 2 · Bronze layer | 2026-10-28 |
| Step 3 · Ingestion | 2026-10-30 |
| Step 4 · Warehouse | 2026-10-31 |
| Step 5 · dbt and the medallion | 2026-11-03 |
| Step 6 · Packaged jobs | 2026-11-04 |
| Step 7 · Orchestration | 2026-11-06 |
| Step 8 · Infrastructure as code | 2026-11-04 |
| Step 9 · FinOps | 2026-11-06 |
| Step 10 · Security and governance | 2026-11-06 |
| Step 11 · Ready to defend | 2026-11-09 |

## Issues

| # | Task | Milestone | Who | Start | Target | Status |
|---|---|---|---|---|---|---|
| 1 | Team table in README | Step 1 · Start the platform | fefelbrn | 2026-10-20 | 2026-10-20 | Done |
| 2 | docs/data-flows.md, with the three questions answered | Step 1 · Start the platform | fefelbrn | 2026-10-20 | 2026-10-20 | Done |
| 3 | ADR-0001 target architecture | Step 1 · Start the platform | fefelbrn | 2026-10-20 | 2026-10-20 | Done |
| 4 | docs/architecture.md: context, diagram, layer guarantees | Step 1 · Start the platform | fefelbrn | 2026-10-20 | 2026-10-21 | Done |
| 5 | docs/model/star-daily-demand.md, grain in one sentence | Step 1 · Start the platform | fefelbrn | 2026-10-20 | 2026-10-20 | Done |
| 6 | Repo private, every member and the teacher accepted, mail sent | Step 1 · Start the platform | fefelbrn | 2026-10-26 | 2026-10-27 | In Progress |
| 7 | Step 1 PR reviewed, one commit per member (Côme: GitHub handle in README) | Step 1 · Start the platform | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-10-27 | 2026-10-28 | Todo |
| 8 | Bronze as partitioned Parquet in the group bucket, unmodified | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-28 | In Progress |
| 9 | ADR-0002 bronze layout, from our own measurements | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-21 | Done |
| 10 | docs/data-dictionary.md v1, personal-data columns marked | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-21 | Done |
| 11 | infra/lifecycle.json and infra/iam.md checked against the bucket with gcloud | Step 2 · Bronze layer | ngilhodes-netizen | 2026-10-27 | 2026-10-28 | Todo |
| 12 | docs/costs.md: monthly cost, prices and their date | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-21 | Done |
| 13 | Diagram shows the bucket, region, layout, readers | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-21 | Done |
| 14 | Step 2 PR reviewed, one commit per member | Step 2 · Bronze layer | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-10-27 | 2026-10-28 | Todo |
| 15 | Connector PostgreSQL → bronze, seven streams, pwd/card_no/cvv deselected, evidence in ingestion/ | Step 3 · Ingestion | ugozchi | 2026-10-27 | 2026-10-30 | Todo |
| 16 | ingestion/extract_<table>.py: incremental cursor, retries with backoff, credentials from env | Step 3 · Ingestion | ugozchi | 2026-10-27 | 2026-10-30 | Todo |
| 17 | ingestion/consume_clickstream.py: partitioned Parquet, delivery guarantee in the docstring | Step 3 · Ingestion | comebonneviale07-web | 2026-10-27 | 2026-10-30 | Todo |
| 18 | ingestion/clickstream.schema.json, enforced by the consumer per schema_version | Step 3 · Ingestion | comebonneviale07-web | 2026-10-27 | 2026-10-30 | Todo |
| 19 | Dead letter queue in bronze/_dlq/, tested with a broken event | Step 3 · Ingestion | comebonneviale07-web | 2026-10-28 | 2026-10-30 | Todo |
| 20 | docs/ingestion-failure-modes.md, credentials and keys to revoke | Step 3 · Ingestion | ngilhodes-netizen | 2026-10-28 | 2026-10-30 | Todo |
| 21 | ADR-0003 ingestion modes | Step 3 · Ingestion | ugozchi | 2026-10-28 | 2026-10-30 | Todo |
| 22 | Data dictionary: clickstream fields and connector columns | Step 3 · Ingestion | ngilhodes-netizen | 2026-10-28 | 2026-10-30 | Todo |
| 23 | Diagram: three arrows into bronze | Step 3 · Ingestion | ugozchi | 2026-10-30 | 2026-10-30 | Todo |
| 24 | Step 3 PR reviewed, one commit per member | Step 3 · Ingestion | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-10-30 | 2026-10-30 | Todo |
| 25 | Working set loaded as native tables, the rest left external with a reason | Step 4 · Warehouse | fefelbrn | 2026-10-28 | 2026-10-31 | Todo |
| 26 | Partitioning and clustering, before/after bytes processed, cache off | Step 4 · Warehouse | ngilhodes-netizen | 2026-10-28 | 2026-10-31 | Todo |
| 27 | Materialised view for daily demand, collapse ratio checked | Step 4 · Warehouse | ngilhodes-netizen | 2026-10-28 | 2026-10-31 | Todo |
| 28 | Three analytical queries with measured cost | Step 4 · Warehouse | fefelbrn | 2026-10-28 | 2026-10-31 | Todo |
| 29 | ADR-0004 warehouse pricing, with the crossover arithmetic | Step 4 · Warehouse | ngilhodes-netizen | 2026-10-29 | 2026-10-31 | Todo |
| 30 | docs/runbooks/slow-query.md | Step 4 · Warehouse | comebonneviale07-web | 2026-10-29 | 2026-10-31 | Todo |
| 31 | maximum_bytes_billed set, located, and seen to trip | Step 4 · Warehouse | ugozchi | 2026-10-29 | 2026-10-31 | Todo |
| 32 | Step 4 PR reviewed, one commit per member | Step 4 · Warehouse | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-10-31 | 2026-10-31 | Todo |
| 33 | dbt project in transform/, builds from a clean checkout | Step 5 · dbt and the medallion | fefelbrn | 2026-10-30 | 2026-11-03 | Todo |
| 34 | sources.yml with freshness thresholds and their reasons | Step 5 · dbt and the medallion | fefelbrn | 2026-10-30 | 2026-11-03 | Todo |
| 35 | Staging models, one per source, each fixing a named defect | Step 5 · dbt and the medallion | fefelbrn,comebonneviale07-web | 2026-10-30 | 2026-11-03 | Todo |
| 36 | Gold star schema, grain declared in each description | Step 5 · dbt and the medallion | fefelbrn | 2026-10-31 | 2026-11-03 | Todo |
| 37 | Grain tests and relationships, fan-out handled not deleted | Step 5 · dbt and the medallion | Tomoroshimaru | 2026-10-31 | 2026-11-03 | Todo |
| 38 | docs/acceptance-criteria.md, linked to the tests | Step 5 · dbt and the medallion | ugozchi | 2026-11-01 | 2026-11-03 | Todo |
| 39 | docs/lineage.md with the graph | Step 5 · dbt and the medallion | ngilhodes-netizen | 2026-11-02 | 2026-11-03 | Todo |
| 40 | ADR-0005 materialisations | Step 5 · dbt and the medallion | comebonneviale07-web | 2026-11-01 | 2026-11-03 | Todo |
| 41 | Step 5 PR reviewed, one commit per member | Step 5 · dbt and the medallion | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-03 | 2026-11-03 | Todo |
| 42 | Dockerfiles for ingestion and transform: pinned both ends, non-root | Step 6 · Packaged jobs | Tomoroshimaru | 2026-11-02 | 2026-11-04 | Todo |
| 43 | .dockerignore excluding .env and the virtualenv | Step 6 · Packaged jobs | Tomoroshimaru | 2026-11-02 | 2026-11-02 | Todo |
| 44 | Both images pushed, tagged with a date or SHA, never latest | Step 6 · Packaged jobs | Tomoroshimaru | 2026-11-03 | 2026-11-04 | Todo |
| 45 | docs/reproduce.md: transcript, image deleted and pulled back, matching digests | Step 6 · Packaged jobs | comebonneviale07-web | 2026-11-03 | 2026-11-04 | Todo |
| 46 | README installation notes, tested by someone from another group | Step 6 · Packaged jobs | ngilhodes-netizen | 2026-11-03 | 2026-11-04 | Todo |
| 47 | ADR-0006 image tags, with the retention policy and a deletion actually run | Step 6 · Packaged jobs | ugozchi | 2026-11-03 | 2026-11-04 | Todo |
| 48 | Step 6 PR reviewed, one commit per member | Step 6 · Packaged jobs | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-04 | 2026-11-04 | Todo |
| 49 | DAG in orchestration/dags/ running the containers end to end | Step 7 · Orchestration | Tomoroshimaru | 2026-11-03 | 2026-11-06 | Todo |
| 50 | docs/orchestration.md: idempotency mechanism per writing task | Step 7 · Orchestration | fefelbrn | 2026-11-04 | 2026-11-06 | Todo |
| 51 | Retries with a sensible delay, on_failure_callback alert to a named person | Step 7 · Orchestration | Tomoroshimaru | 2026-11-04 | 2026-11-06 | Todo |
| 52 | Quality gate fired with a poison row, what reached the marts recorded | Step 7 · Orchestration | fefelbrn | 2026-11-05 | 2026-11-06 | Todo |
| 53 | Back-fill run, prediction written down first | Step 7 · Orchestration | ngilhodes-netizen | 2026-11-05 | 2026-11-06 | Todo |
| 54 | docs/runbooks/failed-run.md | Step 7 · Orchestration | comebonneviale07-web | 2026-11-05 | 2026-11-06 | Todo |
| 55 | ADR-0007 idempotency | Step 7 · Orchestration | ugozchi | 2026-11-05 | 2026-11-06 | Todo |
| 56 | Step 7 PR reviewed, one commit per member | Step 7 · Orchestration | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-06 | Todo |
| 57 | Bucket, datasets, service account in infra/terraform/, imported to No changes | Step 8 · Infrastructure as code | ugozchi | 2026-10-31 | 2026-11-04 | Todo |
| 58 | Remote state in a versioned gcs bucket, provider pinned, lock file committed | Step 8 · Infrastructure as code | ugozchi | 2026-10-31 | 2026-11-02 | Todo |
| 59 | CI: terraform fmt -check and validate on every PR | Step 8 · Infrastructure as code | Tomoroshimaru | 2026-11-01 | 2026-11-04 | Todo |
| 60 | A drift caused, caught and written up in docs/infra.md | Step 8 · Infrastructure as code | comebonneviale07-web | 2026-11-03 | 2026-11-04 | Todo |
| 61 | docs/infra.md: one line per resource, why it exists | Step 8 · Infrastructure as code | ngilhodes-netizen | 2026-11-02 | 2026-11-04 | Todo |
| 62 | ADR-0008 remote state | Step 8 · Infrastructure as code | fefelbrn | 2026-11-02 | 2026-11-04 | Todo |
| 63 | Step 8 PR reviewed, one commit per member | Step 8 · Infrastructure as code | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-04 | 2026-11-04 | Todo |
| 64 | Label convention on every Terraform resource | Step 9 · FinOps | ugozchi | 2026-11-03 | 2026-11-06 | Todo |
| 65 | docs/costs.md: the convention, justified, and what is already unattributable | Step 9 · FinOps | ngilhodes-netizen | 2026-11-03 | 2026-11-06 | Todo |
| 66 | Budget alert reaching a named person, and what it does not stop | Step 9 · FinOps | ngilhodes-netizen | 2026-11-03 | 2026-11-06 | Todo |
| 67 | Largest cost by SKU and by shape | Step 9 · FinOps | ngilhodes-netizen | 2026-11-04 | 2026-11-06 | Todo |
| 68 | One optimisation: before, after, units, failure condition | Step 9 · FinOps | fefelbrn | 2026-11-04 | 2026-11-06 | Todo |
| 69 | Cost ledger: one row per resource, price and date | Step 9 · FinOps | ngilhodes-netizen | 2026-11-04 | 2026-11-06 | Todo |
| 70 | ADR-0009 cost attribution | Step 9 · FinOps | comebonneviale07-web | 2026-11-04 | 2026-11-06 | Todo |
| 71 | Step 9 PR reviewed, one commit per member | Step 9 · FinOps | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-06 | Todo |
| 72 | docs/governance.md: every column with class and owner, free text unclassified | Step 10 · Security and governance | fefelbrn | 2026-11-03 | 2026-11-06 | Todo |
| 73 | Access matrix, with a route for each no | Step 10 · Security and governance | fefelbrn | 2026-11-03 | 2026-11-06 | Todo |
| 74 | Audit log read before tagging: who reads the dataset | Step 10 · Security and governance | ngilhodes-netizen | 2026-11-03 | 2026-11-04 | Todo |
| 75 | Two columns tagged through Terraform, enforcement verified by a refusal | Step 10 · Security and governance | fefelbrn | 2026-11-04 | 2026-11-06 | Todo |
| 76 | One grant narrowed, reason in the commit; gaps written down | Step 10 · Security and governance | ugozchi | 2026-11-04 | 2026-11-06 | Todo |
| 77 | docs/runbooks/erasure.md, run once on a real identifier | Step 10 · Security and governance | comebonneviale07-web | 2026-11-04 | 2026-11-06 | Todo |
| 78 | ADR-0010 data classification | Step 10 · Security and governance | Tomoroshimaru | 2026-11-04 | 2026-11-06 | Todo |
| 79 | Step 10 PR reviewed, one commit per member | Step 10 · Security and governance | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-06 | Todo |
| 80 | Each member claims two ADRs, none only their own | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-07 | Todo |
| 81 | Cross-questioning: each member on a decision they did not write | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-07 | 2026-11-09 | Todo |
| 82 | Video, 5–8 min, pipeline running, everyone speaks, linked from README | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-08 | Todo |
| 83 | Pitch, 10 min against a clock, with something that went wrong | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-07 | 2026-11-09 | Todo |
| 84 | Architecture diagram matches what we built | Step 11 · Ready to defend | fefelbrn | 2026-11-06 | 2026-11-07 | Todo |
