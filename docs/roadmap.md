# Roadmap: Albert's Marketplace platform

Source of the GitHub Project, pushed with `scripts/push_roadmap.sh`. One row = one issue, grouping the deliverables of a project step. Dates are YYYY-MM-DD. Who = GitHub handles, comma-separated, or `?`. Status = Todo | In Progress | Done. The defence is on 10 November.

Every step also needs a reviewed pull request and one commit per member; that rule is not repeated as an issue.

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
| 1 | Step 1 docs: team, data flows, ADR-0001, architecture, star schema | Step 1 · Start the platform | fefelbrn | 2026-10-20 | 2026-10-21 | Done |
| 2 | Repo private, every member and the teacher accepted, mail sent | Step 1 · Start the platform | fefelbrn | 2026-10-26 | 2026-10-27 | In Progress |
| 3 | First reviewed PR, one commit per member (Côme: GitHub handle in README) | Step 1 · Start the platform | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-10-27 | 2026-10-28 | Todo |
| 4 | Bronze as partitioned Parquet in the group bucket, unmodified | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-28 | In Progress |
| 5 | ADR-0002, data dictionary v1, costs, diagram with the bucket | Step 2 · Bronze layer | fefelbrn | 2026-10-21 | 2026-10-21 | Done |
| 6 | infra/lifecycle.json and infra/iam.md checked against the bucket | Step 2 · Bronze layer | ngilhodes-netizen | 2026-10-27 | 2026-10-28 | Todo |
| 7 | Connector PostgreSQL → bronze, seven streams, secret columns deselected | Step 3 · Ingestion | ugozchi | 2026-10-27 | 2026-10-30 | Todo |
| 8 | ingestion/extract_<table>.py: incremental, retries, credentials from env | Step 3 · Ingestion | ugozchi | 2026-10-27 | 2026-10-30 | Todo |
| 9 | Clickstream consumer, JSON schema enforced, dead letter queue tested | Step 3 · Ingestion | comebonneviale07-web | 2026-10-27 | 2026-10-30 | Todo |
| 10 | Failure modes, ADR-0003, dictionary and diagram updated | Step 3 · Ingestion | ngilhodes-netizen,ugozchi | 2026-10-28 | 2026-10-30 | Todo |
| 11 | Native tables, partitioning and clustering with before/after numbers | Step 4 · Warehouse | ngilhodes-netizen,fefelbrn | 2026-10-28 | 2026-10-31 | Todo |
| 12 | Daily-demand materialised view, three costed queries, cap seen to trip | Step 4 · Warehouse | ngilhodes-netizen,ugozchi | 2026-10-28 | 2026-10-31 | Todo |
| 13 | ADR-0004 warehouse pricing and the slow-query runbook | Step 4 · Warehouse | comebonneviale07-web,ngilhodes-netizen | 2026-10-29 | 2026-10-31 | Todo |
| 14 | transform/: sources with freshness, one staging model per source | Step 5 · dbt and the medallion | fefelbrn,comebonneviale07-web | 2026-10-30 | 2026-11-03 | Todo |
| 15 | Gold star schema, grain tests, fan-out handled | Step 5 · dbt and the medallion | fefelbrn,Tomoroshimaru | 2026-10-31 | 2026-11-03 | Todo |
| 16 | Acceptance criteria as tests, lineage graph | Step 5 · dbt and the medallion | ugozchi,ngilhodes-netizen | 2026-11-01 | 2026-11-03 | Todo |
| 17 | ADR-0005 materialisations | Step 5 · dbt and the medallion | comebonneviale07-web | 2026-11-01 | 2026-11-03 | Todo |
| 18 | Dockerfiles and .dockerignore, images pushed with a real tag | Step 6 · Packaged jobs | Tomoroshimaru | 2026-11-02 | 2026-11-04 | Todo |
| 19 | docs/reproduce.md with matching digests, README install notes | Step 6 · Packaged jobs | comebonneviale07-web,ngilhodes-netizen | 2026-11-03 | 2026-11-04 | Todo |
| 20 | ADR-0006 image tags and retention, a deletion actually run | Step 6 · Packaged jobs | ugozchi | 2026-11-03 | 2026-11-04 | Todo |
| 21 | Airflow DAG end to end, retries, failure alert to a named person | Step 7 · Orchestration | Tomoroshimaru | 2026-11-03 | 2026-11-06 | Todo |
| 22 | Idempotency per writing task and ADR-0007 | Step 7 · Orchestration | fefelbrn,ugozchi | 2026-11-04 | 2026-11-06 | Todo |
| 23 | Quality gate fired with a poison row, back-fill with a prediction | Step 7 · Orchestration | fefelbrn,ngilhodes-netizen | 2026-11-05 | 2026-11-06 | Todo |
| 24 | docs/runbooks/failed-run.md | Step 7 · Orchestration | comebonneviale07-web | 2026-11-05 | 2026-11-06 | Todo |
| 25 | Terraform: bucket, datasets, service account imported; remote state; provider pinned | Step 8 · Infrastructure as code | ugozchi | 2026-10-31 | 2026-11-04 | Todo |
| 26 | CI: terraform fmt and validate on every PR | Step 8 · Infrastructure as code | Tomoroshimaru | 2026-11-01 | 2026-11-04 | Todo |
| 27 | Drift caught, docs/infra.md, ADR-0008 remote state | Step 8 · Infrastructure as code | comebonneviale07-web,ngilhodes-netizen | 2026-11-02 | 2026-11-04 | Todo |
| 28 | Labels through Terraform, convention in docs/costs.md | Step 9 · FinOps | ugozchi,ngilhodes-netizen | 2026-11-03 | 2026-11-06 | Todo |
| 29 | Budget alert, largest cost, one measured optimisation | Step 9 · FinOps | ngilhodes-netizen | 2026-11-04 | 2026-11-06 | Todo |
| 30 | Cost ledger and ADR-0009 cost attribution | Step 9 · FinOps | ngilhodes-netizen,comebonneviale07-web | 2026-11-04 | 2026-11-06 | Todo |
| 31 | docs/governance.md: classification policy and access matrix | Step 10 · Security and governance | fefelbrn | 2026-11-03 | 2026-11-06 | Todo |
| 32 | Audit log, two columns tagged and refused, one grant narrowed | Step 10 · Security and governance | fefelbrn,ugozchi,ngilhodes-netizen | 2026-11-04 | 2026-11-06 | Todo |
| 33 | docs/runbooks/erasure.md, run once | Step 10 · Security and governance | comebonneviale07-web | 2026-11-04 | 2026-11-06 | Todo |
| 34 | ADR-0010 data classification | Step 10 · Security and governance | Tomoroshimaru | 2026-11-04 | 2026-11-06 | Todo |
| 35 | Each member claims two ADRs, cross-questioning rehearsal | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-09 | Todo |
| 36 | Video, 5–8 min, pipeline running, everyone speaks, linked from README | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-06 | 2026-11-08 | Todo |
| 37 | Pitch rehearsed against a clock, diagram matches what we built | Step 11 · Ready to defend | Tomoroshimaru,ugozchi,ngilhodes-netizen,comebonneviale07-web | 2026-11-07 | 2026-11-09 | Todo |
