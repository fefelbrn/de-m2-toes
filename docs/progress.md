# Progress

Where each project step stands, issue by issue. Updated at the end of every work session. Dates and owners are in [roadmap.md](roadmap.md) and the GitHub Project.

Last update: 2026-11-02. IDs are step.number; the GitHub number follows in brackets. Status: ✅ done · 🟡 in progress · ⬜ not started.

Two rules apply to every step and are not issues of their own: the work reaches `main` through a pull request reviewed by another member, and every member pushes at least one commit. Today only fefelbrn has committed, and the one pull request merged (#76, issue 3.1) had no review from another member, so no step is complete yet.

## Step 1 · Start the platform

| Issue | Status |
|---|---|
| 1.1 Step 1 docs: team, data flows, ADR-0001, architecture, star schema (#38) | ✅ |
| 1.2 Repo private, every member and the teacher accepted, mail sent (#39) | 🟡 |
| 1.3 First reviewed PR, one commit per member (#40) | ⬜ |

**1.1 ✅** Written on 2026-10-20 and 21 in the first group repo, moved here on 2026-10-26 because that repo was public, had issues disabled and we had no admin rights on it.

- `README.md`: team table with names and GitHub handles.
- `docs/data-flows.md`: one row per flow (source, data, consumer, frequency, format), and the three questions answered under the matrix.
- `docs/adr/0001-target-architecture.md`: two-tier platform (raw files in Cloud Storage, modelled layers in BigQuery), the four options, six criteria scored, consequences.
- `docs/architecture.md`: context, Mermaid diagram, bronze/silver/gold table with what each layer guarantees.
- `docs/model/star-daily-demand.md`: grain "one row per product, per country, per day", dimensions, facts.

**1.2 🟡** The repo is private, owned by fefelbrn, named `de-M2-toes`, renamed `de-m2-toes` (lowercase, as the brief asks) on 2026-11-08. Thomas and Ugo have accepted.

- [ ] Rename to `de-m2-toes`: the brief asks for lower case. Before the mail, never after.
- [ ] Nicolas, Côme and the teacher (Charlestng) accept their invitation (expires after seven days).
- [ ] Mail to the teacher, subject `MSA-DAT09-02 | L01-REPO | <cohort> | <group>`, with the repo address and the five names.

**1.3 ⬜**

- [ ] Côme adds his handle to the README through a pull request, reviewed and merged by another member.
- [ ] Thomas, Ugo and Nicolas each push one commit.

## Step 2 · Bronze layer

| Issue | Status |
|---|---|
| 2.1 Bronze as partitioned Parquet in the group bucket, unmodified (#41) | ✅ |
| 2.2 ADR-0002, data dictionary v1, costs, diagram with the bucket (#42) | ✅ |
| 2.3 infra/lifecycle.json and infra/iam.md checked against the bucket (#43) | ✅ |

**2.1 ✅** `gs://data-engineering-i2-toes-futcn`, europe-west1: 25 tables, one zstd Parquet file each under `bronze/<table>/ingest_date=2026-10-20/`, 51.56 MiB. Written by `ingestion/batch/export_to_bronze.py`, which keeps every value as the string the export wrote. `customer` and `payment_details` are left out because they hold passwords and card numbers. Counted again on 2026-10-26.

**2.2 ✅** Written on 2026-10-21.

- `docs/adr/0002-bronze-layout.md`: partition key, format and codec, argued from our exercise 1 measurements.
- `docs/data-dictionary.md`: every column with type, meaning and personal-data flag.
- `docs/costs.md`: monthly cost from published prices, with the date they were read.
- `docs/architecture.md`: the diagram shows the bucket, its region, its layout and who can read it.

**2.3 ✅** On 2026-10-26, `gcloud storage buckets describe` and `get-iam-policy` showed the same lifecycle rules as `infra/lifecycle.json` (Nearline 30 days, Coldline 90, Archive 365) and the same six bindings as `infra/iam.md`. The check is dated in `infra/iam.md`.

Still to do for the step: the pull request `dev` → `main` closing 2.1 and 2.3 (#41, #43), reviewed by another member.

## Step 3 · Ingestion

The exercises were done in personal resources (`gs://data-engineering-i2-feliz`), which do not count for the group.

| Issue | Status |
|---|---|
| 3.1 Connector PostgreSQL → bronze, seven streams, secret columns deselected (#44) | ✅ |
| 3.2 ingestion/extract_<table>.py: incremental, retries, credentials from env (#45) | ✅ |
| 3.3 Clickstream consumer, JSON schema enforced, dead letter queue tested (#46) | ✅ |
| 3.4 Failure modes, ADR-0003, dictionary and diagram updated (#47) | ✅ |

**3.1 ✅** Airbyte (local, `abctl`) copies the company PostgreSQL into `gs://data-engineering-i2-toes-futcn/bronze/postgres/<table>/ingest_date=…/` as Parquet, every 24 hours, Incremental · Append with the table's id as cursor. Nine streams: the seven asked plus `customer` and `payment_details`, with `pwd`, `card_no` and `cvv` deselected. On 2026-10-27 every table in bronze matched `count(*)` in PostgreSQL. Evidence: [ingestion/airbyte/README.md](../ingestion/airbyte/README.md).

The first load took three attempts (out of memory, `bronze/` deleted by mistake and restored from soft delete, cursors kept after the files were gone). These go in 3.4.

**3.2 ✅** `ingestion/extract_orders.py` copies `orders` into `bronze/extract/orders/` with psycopg 3, incrementally on `order_id`, cursor kept in `_state/extract_orders.json` in the group bucket. Credentials from `.env`, retries after 1, 2, 4, 8 s then gives up. Tested on 2026-10-29 (first run, rerun, new rows, database down and back). Evidence: [ingestion/README.md](../ingestion/README.md).

**3.3 ✅** `ingestion/consume_clickstream.py` reads the Kafka topic `clickstream` into `bronze/clickstream/emitted_date=…/`, at least once (offsets committed after the write), partitioned by `emitted_at` because the simulator's clock is 40 days behind. `ingestion/clickstream.schema.json` is checked per `schema_version`; rejects go to `bronze/_dlq/clickstream/`. Tested on 2026-10-30: backlog, restart from the committed offsets, two broken events in the DLQ while the flow kept going. PR #78. Evidence: [ingestion/README.md](../ingestion/README.md).

**3.4 ✅** Written on 2026-10-30.

- `docs/ingestion-failure-modes.md`: the eight failures and two more, four of them honestly "not handled", the incidents of the first Airbyte load, where every credential lives and how to revoke it.
- `docs/adr/0003-ingestion-modes.md`: id cursor for the database (change data capture rejected), consumer group at least once for the clickstream, from our own measurements.
- `docs/data-dictionary.md`: every clickstream field (`buyer_id` and `session_id` pseudonymous), and the four shapes of bronze with their extra columns.
- `docs/architecture.md`: three solid arrows into bronze, the dead letter queue, ADR-0003.

Still to do for the step: the pull request `dev` → `main` closing #44 to #47, reviewed by another member, and a commit from each member.

## Step 4 · Warehouse

Built on 2026-10-30 in datasets of the project, `toes_bronze` and `toes_warehouse` (europe-west1). The tables of the class exercises (`toes_ugo_feliz_thomas_warehouse`, reading a personal bucket) do not count and are not used.

| Issue | Status |
|---|---|
| 4.1 Native tables, partitioning and clustering with before/after numbers (#48) | ✅ |
| 4.2 Daily-demand materialised view, three costed queries, cap seen to trip (#49) | ✅ |
| 4.3 ADR-0004 warehouse pricing and the slow-query runbook (#50) | ✅ |

**4.1 ✅** `warehouse/01_bronze_external.sql` reads the Airbyte files as external tables; `02_native_baseline.sql` copies five tables as native; `03_tuned.sql` partitions `orders` and `order_items` by month and clusters four tables. Measured with the cache off: Q1 41x, Q2 7.8x, Q3 1.0x (table too small to cluster). Evidence: [warehouse-tuning.md](warehouse-tuning.md) §1–2.

**4.2 ✅** `mv_daily_demand` collapse ratio 1.14, `mv_monthly_demand` 2.47; reading August through the daily view costs 36x the partitioned table, so daily demand is served from `order_items_p`. Three queries costed. `maximum_bytes_billed` at 1 GiB in `warehouse/measure.sh`, seen to trip at 1 MB. Evidence: [warehouse-tuning.md](warehouse-tuning.md) §3–5.

**4.3 ✅** [ADR-0004](adr/0004-warehouse-pricing.md): on demand, about 0.06 TiB a month against a crossover near 390 TiB. [Runbook](runbooks/slow-query.md): seven ordered checks for a slow query.

Still to do for the step: the pull request `dev` → `main` closing #48 to #50.

## Step 5 · dbt and the medallion

| Issue | Status |
|---|---|
| 5.1 transform/: sources with freshness, one staging model per source (#51) | ✅ |
| 5.2 Gold star schema, grain tests, fan-out handled (#52) | ✅ |
| 5.3 Acceptance criteria as tests, lineage graph (#53) | ✅ |
| 5.4 ADR-0005 materialisations (#54) | ✅ |

**5.1 ✅** dbt project `toes` in `transform/` (dbt-core 1.12.6, dbt-bigquery 1.12.1). Eight bronze sources with freshness (Airbyte warn 24 h, error 72 h; clickstream warn 1 h, error 24 h): on 2026-11-02, 7 WARN and 1 ERROR, ingestion stopped. One staging view per source in `toes_silver`: deduplicated on the key, renamed, cast, personal address columns dropped. Owner in `meta` and as BigQuery labels on every model. Evidence: [transform/README.md](../transform/README.md).

**5.2 ✅** `int_order_lines` removes the source's copied orders (111,322 pairs, same buyer, payment and lines) and joins the country of the default address only. Gold in `toes_gold`: `fct_daily_demand` (206,075 rows, partitioned by month, clustered by `p_id`, `country`), `dim_product`, `dim_country`, `dim_date`. Grain and fan-out tests pass. Evidence: [transform/README.md](../transform/README.md), Gold section.

**5.3 ✅** Seven acceptance tests in `transform/tests/acceptance/`: 6 pass, AC7 warns on 15 order lines at 0 €. AC3 seen to fail with `buyer_id` added to the fact. Evidence: [model/acceptance-criteria.md](model/acceptance-criteria.md), [model/lineage.md](model/lineage.md).

**5.4 ✅** [ADR-0005](adr/0005-materialisations.md): staging as views, `int_order_lines` and gold as tables, nothing incremental. Measured: a month of demand costs 180 KB from the gold table against 126 MB through the views; `dim_date` fell from 173.6 MiB to 1.7 MB once `int_order_lines` became a table.

Merged into `main` on 2026-11-02 (PR #87), closing #51 to #54. Rebuilt on `dev` after Thomas's fix (test product lines left out): PASS=84, WARN=1 (AC7).

## Step 6 · Packaged jobs

| Issue | Status |
|---|---|
| 6.1 Dockerfiles and .dockerignore, images pushed with a real tag (#55) | ✅ |
| 6.2 docs/reproduce.md with matching digests, README install notes (#56) | ✅ |
| 6.3 ADR-0006 image tags and retention, a deletion actually run (#57) | 🟡 |

**6.1 ✅** Two images in the class registry `europe-west1-docker.pkg.dev/data-engineering-i2/dataeng`, tagged with the git commit they are built from: `toes-ingestion:e0f52c1` (118 MB, both ingestion scripts) and `toes-dbt:e0f52c1` (283 MB, the dbt project). `linux/amd64`, non-root, no secret in the image. Checked on 2026-11-02: the extractor in its container wrote 1,457 new orders to bronze and moved the cursor to 224,883; `dbt debug` in its container connected to BigQuery. Evidence: [ingestion/README.md](../ingestion/README.md), [transform/README.md](../transform/README.md).

**6.2 ✅** `scripts/build_image.sh` builds reproducibly: base pinned by digest, every library in `requirements.lock`, file dates and tag from the commit, no provenance, no `.pyc`. Images `toes-ingestion:769b4d9` and `toes-dbt:769b4d9`; on 2026-11-02 a rebuild with the build cache emptied gave the registry's digest for both. Install notes in the [README](../README.md). Evidence: [reproduce.md](reproduce.md).

**6.3 🟡 Blocked: we cannot delete an image from the registry.** The retention policy has to be applied by a deletion that was actually run. The image to delete is `toes-ingestion:e0f52c1` (issue 6.1): replaced by `769b4d9`, and not reproducible.

On 2026-11-02 at 21:15 we ran the deletion:

```
$ gcloud artifacts docker images delete europe-west1-docker.pkg.dev/data-engineering-i2/dataeng/toes-ingestion:e0f52c1 --delete-tags --quiet
Digests:
- europe-west1-docker.pkg.dev/data-engineering-i2/dataeng/toes-ingestion@sha256:9064cb9c485ea49331cd8e6fe5f644fceaa653d12a6267c654803e8470d588de

Tags:
- europe-west1-docker.pkg.dev/data-engineering-i2/dataeng/toes-ingestion:e0f52c1
ERROR: (gcloud.artifacts.docker.images.delete) PERMISSION_DENIED: Permission 'artifactregistry.tags.delete' denied on resource '//artifactregistry.googleapis.com/projects/data-engineering-i2/locations/europe-west1/repositories/dataeng/packages/toes-ingestion/tags/e0f52c1' (or it may not exist). [...] This command is authenticated as <Féliz's account> which is the active account specified by the [core/account] property.
    permission: artifactregistry.tags.delete
  reason: IAM_PERMISSION_DENIED
exit code 1
```

To be sure the problem is the permission and not the command, we asked the IAM API which permissions our account holds on the registry. `testIamPermissions` returns, among the permissions it is given, those the caller has:

```
$ curl -s -X POST -H "Authorization: Bearer $(gcloud auth print-access-token)" -H "Content-Type: application/json" \
    https://artifactregistry.googleapis.com/v1/projects/data-engineering-i2/locations/europe-west1/repositories/dataeng:testIamPermissions \
    -d '{"permissions": ["artifactregistry.repositories.downloadArtifacts", "artifactregistry.repositories.uploadArtifacts", "artifactregistry.tags.delete", "artifactregistry.versions.delete", "artifactregistry.repositories.update"]}'
{
  "permissions": [
    "artifactregistry.repositories.downloadArtifacts",
    "artifactregistry.repositories.uploadArtifacts"
  ]
}
```

and on the project, for creating a registry of our own:

```
$ curl -s -X POST -H "Authorization: Bearer $(gcloud auth print-access-token)" -H "Content-Type: application/json" \
    https://cloudresourcemanager.googleapis.com/v1/projects/data-engineering-i2:testIamPermissions \
    -d '{"permissions": ["artifactregistry.repositories.create"]}'
{}
```

We can pull and push, nothing else: the rights of the role Artifact Registry Writer. Deleting a tag or an image (`tags.delete`, `versions.delete`) and setting a cleanup policy (`repositories.update`) belong to Artifact Registry Repository Administrator, which we do not have; nor can we create a registry. That is sound for a registry the whole class shares (`group4-…`, `navy-…`, `ytno-…` sit next to ours): a member who could delete could delete another group's images.

Next:

1. Ask the teacher, by mail, for one of two things:
   - **a registry of our own**, `toes`, in europe-west1, with Repository Administrator for the five of us: we run the deletion ourselves, set the retention as a cleanup policy, and import the registry into Terraform in step 8.1;
   - or, if not, **that the teacher runs the deletion** of `toes-ingestion:e0f52c1` and `toes-dbt:e0f52c1`, and sends the output.
2. Once it is done, paste the command and its output into ADR-0006 (`docs/adr/0006-image-tags.md`, the tag scheme and the retention policy) and mark 6.3 ✅.
3. Meanwhile, ADR-0006 is written with the policy; it records this refusal as the reason the policy is not applied yet.

## Step 7 · Orchestration

| Issue | Status |
|---|---|
| 7.1 Airflow DAG end to end, retries, failure alert to a named person (#58) | ✅ |
| 7.2 Idempotency per writing task and ADR-0007 (#59) | ✅ |
| 7.3 Quality gate fired with a poison row, back-fill with a prediction (#60) | ✅ |
| 7.4 docs/runbooks/failed-run.md (#61) | ✅ |

**7.1 ✅** `orchestration/docker-compose.yml` runs our own Airflow 3.3.2 (UI on :8088); `orchestration/dags/toes_daily.py` runs `extract_orders` + `extract_order_items` (toes-ingestion) → `dbt_run` → `dbt_test` (toes-dbt), `@daily`. Each task gets its day from the run (`RUN_DATE={{ data_interval_start | ds }}`); the extractor copies shop day RUN_DATE − 39. First scheduled run, `scheduled__2026-11-04`, no manual step, all green: predicted 259 orders and 432 lines for shop day 2026-09-26 from PostgreSQL, got 259 and 432; dbt run PASS=13, dbt test PASS=70 WARN=1. Retries: 2 on extracts (5 then 10 min), 1 on dbt. The failure alert (a GitHub issue assigned to @fefelbrn) is wired but has not fired yet: it fires in 7.3 with the poison row, it fired in 7.3 ([#94](https://github.com/fefelbrn/de-m2-toes/issues/94), [#95](https://github.com/fefelbrn/de-m2-toes/issues/95)), so 7.1 is ✅. Evidence: [orchestration.md](orchestration.md#first-scheduled-run).

What broke on the way: `platform=` is not an argument of DockerOperator 4.5.9 (DAG import error); naming the images by digest made every task try to pull, because DockerOperator looks local images up by a filter that never matches `name@sha256:…`, and this Airflow has no registry login (403), so the DAG names them by the commit tag `f56c098`, digest noted beside it; in Airflow 3, `@daily` starts the interval at the run's own date, so the 2026-11-04 run covers 2026-11-04, not 2026-11-03.

**7.2 ✅** [orchestration.md](orchestration.md#idempotency-why-running-a-task-twice-is-safe) names one mechanism per writing task (partition replaced, key dedup in staging, `CREATE OR REPLACE`, seed reload) and says the alert callback is not idempotent; [ADR-0007](adr/0007-idempotency.md) gathers the decision and names the one we are least sure about, the extractor's shop day under a drifting clock.

**7.3 ✅** Poison row (null `p_id`, shop day 2026-09-26) with [`orchestration/drills/poison_row.py`](../orchestration/drills/poison_row.py). With `dbt run` then `dbt test` the gate was an alarm: run red, alert #94, and +99,990 of revenue reached `fct_daily_demand`. With `dbt build` it is a lock: run red, alert #95, 29 nodes skipped, gold not rebuilt. Back-fill of runs 2026-10-26 to 2026-10-29 (shop days 2026-09-17 to 09-20): prediction written first, counts matched exactly, silver and gold unchanged. Not predicted: `backfill create` ignores the DAG's `max_active_runs=1` (its own default is 10), so the four builds collided on a seed; next time `--max-active-runs 1`. Evidence: [orchestration.md](orchestration.md#quality-gate).

**7.4 ✅** [runbooks/failed-run.md](runbooks/failed-run.md), in the brief's order: the alert and what it does not say; where to look first; the three breaks of our own week (a login, the image or the DAG file, a test catching bad data) and the rarer ones; "is it safe to rerun" answered from 7.2, with the two cases where it is not (two builds at once, a failed test before the data is fixed); who to tell and when to stop. Every case in it happened on 2026-11-04; the drill corrected two lines of the first draft of orchestration.md (the retry delay, and back-fills ignoring `max_active_runs`).

## Step 8 · Infrastructure as code

| Issue | Status |
|---|---|
| 8.1 Terraform: bucket, datasets, service account imported; remote state; provider pinned (#62) | ✅ |
| 8.2 CI: terraform fmt and validate on every PR (#63) | ✅ |
| 8.3 Drift caught, docs/infra.md, ADR-0008 remote state (#64) | ✅ |

**8.1 ✅** The bronze bucket and the four datasets adopted with `import` blocks: `5 imported, 0 added, 0 changed, 0 destroyed`, then *No changes*. State in `gs://data-engineering-i2-toes-tfstate` (made by hand, versioned), provider `~> 8.9` locked at 8.10.0. 25 resource-level grants for the five of us added in [`iam.tf`](../infra/terraform/iam.tf), *No changes* after. Not adopted, and why, in [infra.md](infra.md#what-is-not-in-terraform-and-why): no service account exists and we cannot create one; the `toes` registry of 6.3 does not exist. Import showed one person as `OWNER` of every dataset, for step 10.

**8.2 ✅** [`terraform.yml`](../.github/workflows/terraform.yml) runs `fmt -check`, `init -backend=false` and `validate` on every PR touching `infra/`, with no credentials. Red on purpose on a misaligned line, green after `terraform fmt` (PR #100, [infra/README.md](../infra/README.md#ci)). Neither a plan in CI (no credentials) nor a required check (no branch protection on the free plan).

**8.3 ✅** Drift: the bronze Nearline rule moved from 30 to 45 days with `gcloud`; `plan` caught it as `1 to change`, as predicted; overwritten, because 45 was our test and 30 is the L02 decision; an incident fix would have been adopted into the code the same day ([infra.md](infra.md#a-drift-we-caused-and-caught), evidence in [evidence/8.3](evidence/8.3/)). [ADR-0008](adr/0008-remote-state.md): state in our own versioned bucket over local or Terraform Cloud; who can read it (the whole class, through the project's default bindings, fixed in step 10); and what losing it costs (restore the last version, or re-import).

## Step 9 · FinOps

| Issue | Status |
|---|---|
| 9.1 Labels through Terraform, convention in docs/costs.md (#65) | ✅ |
| 9.2 Budget alert, largest cost, one measured optimisation (#66) | ✅ |
| 9.3 Cost ledger and ADR-0009 cost attribution (#67) | ✅ |

**9.1 ✅** Four keys, `team`, `environment`, `layer`, `managed_by`; the first three as `default_labels` in the Terraform provider, `layer` per resource. Applied 2026-11-07 15:15:39 UTC (`0 added, 5 changed, 0 destroyed`, then *No changes*); the state bucket labelled by hand (`managed_by=hand`). Everything before that minute is unattributable, and so are queries: a dataset's label does not reach the job that reads it ([costs.md](costs.md#l09-labels)).

**9.2 ✅** No budget we can set or see (no access to the billing account); what a budget does not stop, and the 1 GiB `maximum_bytes_billed` that does. Largest cost: BigQuery analysis, spikes on the days we worked, three times the bytes read because of the 10 MiB minimum per query. Two optimisations measured: one `row_checks` test per model (85 → 47 jobs, 1,020 → 753 MiB billed per build; predicted 640, and why we were wrong), checked against the 7.3 poison row (the gate still locks); four untuned step 4 tables dropped (247.41 → 149.69 MiB). [costs.md](costs.md#l09-one-optimisation-measured).

**9.3 ✅** The ledger: one row per resource, prices read on 2026-11-07 for europe-west1, about $0.26 a month at list price, $0 inside free tiers that the whole class shares; the images are the largest stored resource and the only one without our label ([costs.md](costs.md#l09-the-ledger)). [ADR-0009](adr/0009-cost-attribution.md): labels through Terraform over a project per team, tags or a split by hand; queries still unattributed until dbt labels its jobs; with ten teams, a project per team, not more labels.

## Step 10 · Security and governance

| Issue | Status |
|---|---|
| 10.1 docs/governance.md: classification policy and access matrix (#68) | ✅ |
| 10.2 Audit log, two columns tagged and refused, one grant narrowed (#69) | 🟡 refusal from a non-student account pending |
| 10.3 docs/runbooks/erasure.md, run once (#70) | ✅ |
| 10.4 ADR-0010 data classification (#71) | ✅ |

**10.1 ✅** [governance.md](governance.md): every column of the four datasets (31 tables and views, checked against `INFORMATION_SCHEMA.COLUMNS`) with a class and an owner; free text marked `unclassified`; access matrix for analyst, ML account and engineer, with a route for each no.

**10.2 🟡** Audit before tagging, from `INFORMATION_SCHEMA.JOBS` (Data Access logs are closed to us). Taxonomy `toes-data-classes` and three policy tags in Terraform, engineers as fine-grained readers; `toes_warehouse.review.r_desc` and `orders_p.buyer_id` tagged. **Not refused for our accounts**: Fine-Grained Reader is granted at project level. Tagging bronze `phone` refused by BigQuery (plain external table). Grant narrowed: `toes_warehouse` to `dataViewer`, reason in commit `9b3e5b3`. Gaps in [governance.md](governance.md#gaps-between-the-matrix-and-reality). Waiting on a query from an account without the project-level role.

**10.3 ✅** [runbooks/erasure.md](runbooks/erasure.md) and [`scripts/erasure.py`](../scripts/erasure.py), run once on 2026-11-07 on a real customer: 22 bronze files and 32 rows rewritten, 4 warehouse tables, dbt rebuilt, proof at 0, 5 min 16 s. The test caught the script about to erase another customer's events (shared `event_id`s); the copies that survive are measured: soft delete to 2026-11-14, time travel and fail-safe to 2026-11-21, the shop's database. It also found names, e-mails and card expiry dates landed by Airbyte in files no table reads.

**10.4 ✅** [ADR-0010](adr/0010-data-classification.md): classification enforced by policy tags over a view per consumer, a dataset per level, or trust; argued with what step 10.2 found (a tag bypassed silently, a table that cannot take one), hence gold kept free of personal columns as a second line.

## Step 11 · Ready to defend

| Issue | Status |
|---|---|
| 11.1 Each member claims two ADRs, cross-questioning rehearsal (#72) | ⬜ |
| 11.2 Video, 5–8 min, pipeline running, everyone speaks, linked from README (#73) | ⬜ |
| 11.3 Pitch rehearsed against a clock, diagram matches what we built (#74) | ⬜ |
