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
| Côme Bonneviale | [@comebonneviale07-web](https://github.com/comebonneviale07-web) |

## How we work

- Every change goes through a pull request, reviewed by another member before it reaches `main`.
- Every task is a GitHub issue, planned in the project roadmap. A PR closes its issue with `Closes #N`.
- One decision, one ADR in `docs/adr/`.
- Small commits, with messages that say why.
- No secrets in the repo: no `.env`, service-account keys, `tfstate` or `tfvars`.

## Install

### Run the pipeline's jobs, with Docker and nothing else

On a machine that has only Docker (Desktop on a Mac or Windows), and a Google
account of the school with access to the project. Everything else, `gcloud`
included, comes in a container.

```bash
# 1. Log in to Google inside a container; the login is kept in a Docker volume.
GCLOUD="docker run --rm -it -v toes-gcloud:/root/.config/gcloud gcr.io/google.com/cloudsdktool/google-cloud-cli:slim"
$GCLOUD gcloud auth login --no-launch-browser                      # open the link it prints, paste the code back
$GCLOUD gcloud auth application-default login --no-launch-browser  # same, for the jobs

# 2. Copy the jobs' login out of the volume, so the jobs can mount it read-only.
mkdir -p ~/.config/toes
docker run --rm -v toes-gcloud:/root/.config/gcloud gcr.io/google.com/cloudsdktool/google-cloud-cli:slim \
  cat /root/.config/gcloud/application_default_credentials.json > ~/.config/toes/adc.json

# 3. Let Docker pull from our registry with that login.
docker run --rm -v toes-gcloud:/root/.config/gcloud gcr.io/google.com/cloudsdktool/google-cloud-cli:slim \
  gcloud auth print-access-token \
  | docker login -u oauth2accesstoken --password-stdin https://europe-west1-docker.pkg.dev

# 4. Pull the image the DAG runs, by its tag, and run it: rebuilds silver and gold, runs every test.
REG=europe-west1-docker.pkg.dev/data-engineering-i2/dataeng
docker pull $REG/toes-dbt:15c0437
docker run --rm --platform linux/amd64 \
  -v ~/.config/toes/adc.json:/creds/adc.json:ro -e GOOGLE_APPLICATION_CREDENTIALS=/creds/adc.json \
  $REG/toes-dbt:15c0437 build
```

What you should see: the pull ends with
`Digest: sha256:725454335d5ddef02176a6def755e7d141060991e0aced9ce745d268fdcf1bcb`
(the digest recorded at the push, [docs/reproduce.md](docs/reproduce.md)), and the
run ends with `Done. PASS=… ERROR=0`. The ingestion image runs the same way
(`toes-ingestion:f56c098`, see [ingestion/README.md](ingestion/README.md)); it also
needs the shop's database, which the course's simulator provides.

No key file anywhere: the jobs run with your own Google login, mounted read-only;
the images run as a non-root user and hold no secret.

### Work on the code

For changing the jobs, the dbt models, the DAG or the Terraform, on top of Docker:

| Tool | Version we use | For |
|---|---|---|
| Docker Desktop | 29.7 | Building and running the job images, Airflow |
| Google Cloud CLI (`gcloud`) | any recent | Logging in to BigQuery, Cloud Storage and the image registry |
| Python | 3.13 | Running the jobs and dbt outside Docker |
| Terraform | 1.17 | `infra/terraform/` |
| git, GitHub CLI (`gh`) | any recent | Branches, pull requests |

```bash
git clone https://github.com/fefelbrn/de-M2-toes.git && cd de-M2-toes
gcloud auth login                                    # your account, for the CLI and docker push
gcloud auth application-default login                # your account, for Python, dbt and Terraform
gcloud auth configure-docker europe-west1-docker.pkg.dev
cp .env.example .env                                 # then fill it in; never committed
python3.13 -m venv .venv && .venv/bin/pip install -r transform/requirements.txt pyarrow==25.0.1   # dbt and the drill scripts
python3.13 -m venv .venv-ingestion && .venv-ingestion/bin/pip install -r ingestion/requirements.txt   # ingestion outside Docker
```

Two virtualenvs, not one: `dbt-bigquery 1.12.1` needs `google-cloud-storage < 3.2`
and the ingestion pins `3.17.1`, so one `pip install` of both files stops on
`ResolutionImpossible`. Each job runs in its own image, where the conflict does
not exist.

The jobs ship as Docker images, `toes-ingestion` and `toes-dbt`: how to rebuild
them to the same digest is in [docs/reproduce.md](docs/reproduce.md). Running the
whole platform (the shop simulator, Airflow, Terraform) is in
[presentation/02-lancer-le-projet.md](presentation/02-lancer-le-projet.md).

Step 5 lives where the brief puts it: sources in `transform/models/sources.yml`,
gold models in `transform/models/marts/` (built into the `toes_gold` dataset),
[docs/acceptance-criteria.md](docs/acceptance-criteria.md) and
[docs/lineage.md](docs/lineage.md).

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
