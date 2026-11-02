# Albert's Marketplace data platform

Group project for the Data Engineering & Cloud Infrastructure course (MSA-DAT09-02, Albert School). We build the data platform of Albert's Marketplace, a fictional European beauty marketplace, on Google Cloud.

## The problem

The shop runs on one PostgreSQL database, and the analysts query it directly. Their reports disagree on revenue because orders are duplicated, the database keeps no history, and saved cards and passwords sit in the tables they read. The ML team also wants units sold per product, per country, per day, refreshed daily, and nothing computes it today.

## What we build

A two-tier platform: raw files in Cloud Storage, modelled layers in BigQuery.

| Layer | Where | What it holds |
|---|---|---|
| Bronze | Cloud Storage, Parquet | Every raw extract, unchanged, one partition per load. No secrets |
| Silver | BigQuery, built with dbt | Typed, deduplicated tables: one version of each fact |
| Gold | BigQuery, built with dbt | Answer tables, such as daily demand per product and country, with tests |

Around it: ingestion jobs (batch, clickstream, CDC), Docker images, an Airflow DAG, Terraform for the infrastructure, cost controls and a security baseline.

## Team

| Name | GitHub |
|---|---|
| Thomas Alaph | [@Tomoroshimaru](https://github.com/Tomoroshimaru) |
| Féliz Luberne | [@fefelbrn](https://github.com/fefelbrn) |
| Ugo Zanchi | [@ugozchi](https://github.com/ugozchi) |
| Nicolas Gilhodes | [@ngilhodes-netizen](https://github.com/ngilhodes-netizen) |
| Côme Bonneviale | |

## How we work

- Every change goes through a pull request, reviewed by another member before it reaches `main`.
- Every task is a GitHub issue, planned in the project roadmap. A PR closes its issue with `Closes #N`.
- One decision, one ADR in `docs/adr/`.
- Small commits, with messages that say why.
- No secrets in the repo: no `.env`, service-account keys, `tfstate` or `tfvars`.

## Install

What a member needs on a laptop, from scratch:

| Tool | Version we use | For |
|---|---|---|
| Docker Desktop | 29.7 | Building and running the job images |
| Google Cloud CLI (`gcloud`) | any recent | Logging in to BigQuery, Cloud Storage and the image registry |
| Python | 3.13 | Running the jobs and dbt outside Docker |
| git, GitHub CLI (`gh`) | any recent | Branches, pull requests |

```bash
git clone https://github.com/fefelbrn/de-M2-toes.git && cd de-M2-toes
gcloud auth login                                    # your account, for the CLI and docker push
gcloud auth application-default login                # your account, for Python and dbt
gcloud auth configure-docker europe-west1-docker.pkg.dev
cp .env.example .env                                 # then fill it in; never committed
python3.13 -m venv .venv && source .venv/bin/activate
pip install -r ingestion/requirements.txt -r transform/requirements.txt
```

Nobody uses a key file: every tool runs with its member's own Google login. The jobs also ship as Docker images, `toes-ingestion` and `toes-dbt`: how to rebuild them to the same digest is in [docs/reproduce.md](docs/reproduce.md).

## Layout

```
docs/
  architecture.md     target architecture and medallion layers
  data-flows.md       data-flow matrix
  data-dictionary.md  bronze tables and columns
  costs.md            cost ledger
  reproduce.md        rebuild our Docker images to the digests in the registry
  roadmap.md          source of the GitHub Project (milestones, issues, dates)
  adr/                architecture decision records, 0001 to 0010
  model/              dimensional model sketches
  runbooks/           what to do when it breaks
ingestion/            pipelines into bronze (connector, extractor, clickstream consumer)
warehouse/            BigQuery DDL and the daily-demand materialised view
transform/            dbt project: staging (silver), marts (gold), tests
orchestration/dags/   Airflow DAG
infra/                IAM, bucket lifecycle; infra/terraform/ from step 8
scripts/              repo tooling (push_roadmap.sh: roadmap.md to GitHub Project; build_image.sh: reproducible image builds)
```
