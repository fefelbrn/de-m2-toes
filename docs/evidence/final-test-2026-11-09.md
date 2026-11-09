# Final test, 2026-11-09: the whole platform from a fresh clone

Issue #126. One pass over steps 0 to 11 the day before the defence, from a fresh
clone of `main` (`a8a54a2`), following the docs as written. Run by Ugo
(@ugozchi). Anything that did not behave as documented is listed in
[What to fix](#what-to-fix) rather than fixed in the same commit.

**Machine:** Apple M4 Pro, macOS (Darwin 25.3), Docker Desktop with Docker 27.4.0
(Linux kernel 6.10.14, BuildKit 0.17.3), gcloud 588, Python 3.13.7, Terraform
1.17.1, dbt 1.12.6 with dbt-bigquery 1.12.1. The team's own runs used Docker 29.7.

**Status:** ✅ as documented · ⚠️ works, but the doc is wrong or incomplete · ❌ does not work as documented · ⏳ not done yet

## Summary

| Step | Result |
|---|---|
| 0 · Repo | ✅ clean clone, no secret tracked · ⚠️ 3 broken links · ⚠️ teacher not a collaborator · ❌ #40 not met |
| 1 · Install with Docker only | ✅ digest `725454…`, `build` ends `ERROR=0` |
| 2 · Install to work on the code | ✅ both virtualenvs, `dbt debug` connects |
| 3 · Bronze and ingestion | ✅ lifecycle, no secret in bronze, cursor, clickstream, DLQ · ⚠️ `infra/iam.md` behind `iam.tf` · ❌ ingestion image missing from the registry |
| 4 · Warehouse | ✅ same bytes as `docs/warehouse-tuning.md`, cap trips · ❌ `02` and `03` erase step 10's policy tags |
| 5 · dbt | ✅ `PASS=51 WARN=1 ERROR=0`, AC1 to AC7, totals agree · ⚠️ `docs/lineage.md` incomplete |
| 6 · Images | ✅ non-root, no secret · ❌ not reproducible from a fresh clone · ❌ `build_image.sh` fails on Docker 27 |
| 7 · Orchestration | ✅ DAG loads, run green, rerun gives the same counts, back-fill dry run · ⚠️ Airflow needs a workaround on Apple M4 · ⏳ poison-row drill and alert |
| 8 · Terraform and CI | ✅ `fmt`, `validate`, `plan`: No changes · ⏳ workflow on the PR |
| 9 · FinOps | ✅ labels everywhere · ❌ no budget alert (known, in `docs/costs.md`) |
| 10 · Security and governance | ✅ AC3 · ⏳ tagged column refused, erasure "Prove it" |
| 11 · Defence | ⏳ diagram, video (#73), pitch (#74) · ❌ #40 |

## 0 · Repo

- `git status` clean after the clone. `git ls-files | grep -Ei '\.env$|tfstate|tfvars|key|credentials'` returns nothing.
- `de-M2-toes` appears once, in `docs/progress.md:25`, which tells the story of the rename: kept on purpose.
- 287 Markdown links checked in 45 files (`README.md`, `docs/`, `presentation/`, every `*/README.md`), relative paths and anchors. **3 broken:**
  - `docs/governance.md:20` → `data-dictionary.md#not-landed-tables-holding-secrets`: the heading is now "Tables holding secrets: what is landed and what is not".
  - `docs/progress.md:116` → `model/acceptance-criteria.md` and `model/lineage.md`: both files are in `docs/`, not `docs/model/`.
- Collaborators: `Tomoroshimaru`, `fefelbrn`, `ugozchi`, `comebonneviale07-web`, `ngilhodes-netizen`. **`Charlestng` is not one.** A pending invitation may exist, but listing invitations needs admin rights (fefelbrn). #39 is still open.
- **#40, every member on `main` through a reviewed PR: not met.** 49 PRs merged, all opened by fefelbrn, 2 of them with an approval. Commits on `main` by author: Féliz 116, Thomas 5 (2 of them his own changes), Nicolas 1 and Côme 1 (merge commits), Ugo 0 before this commit.

## 1 · Install with Docker and nothing else

Logged in with the host's `gcloud` and `docker login` with a short-lived token, instead of the containerised login of README steps 1 to 3.

```text
$ docker pull $REG/toes-dbt:15c0437
Digest: sha256:725454335d5ddef02176a6def755e7d141060991e0aced9ce745d268fdcf1bcb
$ docker run --rm --platform linux/amd64 -v …/adc.json:/creds/adc.json:ro -e GOOGLE_APPLICATION_CREDENTIALS=/creds/adc.json $REG/toes-dbt:15c0437 build
08:53:59  Running with dbt=1.12.6
08:54:21  Done. PASS=51 WARN=1 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=52
```

## 2 · Install to work on the code

- `.venv` (`transform/requirements.txt` + `pyarrow==25.0.1`) and `.venv-ingestion` (`ingestion/requirements.txt`) both install, with no `ResolutionImpossible`; `pip check` is clean in `.venv-ingestion`.
- `dbt debug --profiles-dir .`: `Connection test: OK connection ok`, `All checks passed!`

## 3 · Bronze and ingestion

**Bucket.** The live lifecycle matches `infra/lifecycle.json` rule for rule (Nearline at 30 days, Coldline at 90, Archive at 365, `bronze/` only). Uniform access on, public access prevention enforced, labels `team=toes`, `environment=prod`, `layer=bronze`, `managed_by=terraform`.

**IAM, ⚠️.** Live: the 6 default bindings, plus `roles/storage.objectAdmin` for the five of us, which `infra/terraform/iam.tf` added in step 8. `infra/iam.md` still says "we have added none" and lists the members' row under "What we want instead (not applied yet)".

**No secret in bronze.** All 123 objects of the bucket read (the footer of each of the 121 Parquet files, the whole of the DLQ `.jsonl` and the cursor `.json`), searched for `pwd|passw|card_no|card_num|cvv|cvc|secret`: **0 hits**. `payment_details` keeps `expiry_date` and `billing_address`, no card number; `customer` has no password.

**`extract_orders.py`, run four times.** The cursor only moves forward, and a run with nothing new writes nothing:

| Run | Output | Cursor |
|---|---|---|
| before | | 224,883 (2026-11-02) |
| 1 | `orders: 95952 rows, order_id 224884 to 321107` | 321,107 |
| 2 | `orders: 1 rows, order_id 321108 to 321108`: an order placed in between, the load generator was running | 321,108 |
| 3, load generator paused | `orders: 17 rows, order_id 321109 to 321125`: the orders placed before the pause | 321,125 |
| 4 | `orders: no row after order_id = 321125`, nothing written | 321,125 |

**`consume_clickstream.py`.** The consumer group `bronze-clickstream` did not exist in this machine's Kafka, and the consumer starts at `earliest`: it would have replayed 1.26 million events from another simulator instance, whose `order_id`s collide with those already in bronze (see the warning in step 7), and broken AC4. So the group was first set to the latest offsets (`kafka-consumer-groups --reset-offsets --to-latest`), then `{broken json from the 2026-11-09 final test` was sent to the topic and the consumer ran for 50 seconds:

- 9 files under `bronze/clickstream/emitted_date=2026-11-09/`, between 224 and 516 events each, offsets committed after each one.
- In `bronze/_dlq/clickstream/failed_date=2026-11-09/`: `"reason": "not JSON: Expecting property name enclosed in double quotes: line 1 column 2 (char 1)"`, partition 1, offset 418675.

**Image `toes-ingestion:f56c098`, ❌.** `docker pull` answers `not found`. The registry holds `toes-ingestion` only as `769b4d9`, `e0f52c1` and two untagged digests; none is the `sha256:0715ca4d…` noted in `docs/reproduce.md` and in `orchestration/dags/toes_daily.py`. The audit log shows no deletion of that tag in 30 days: it was most likely never pushed, and lives only on the machine that ran the DAG. **The DAG cannot run on any other machine.** For this test, the image was rebuilt from `main` and loaded locally under the same tag, not pushed (`sha256:eb60db…`, see step 6). It runs as documented:

```text
$ docker run --rm --platform linux/amd64 --env-file .env -e DATABASE_URL=…host.docker.internal… … $REG/toes-ingestion:f56c098
orders: 321 rows, order_id 321126 to 321449 -> gs://data-engineering-i2-toes-futcn/bronze/extract/orders/ingest_date=2026-11-09/orders_321126-321449.parquet
```

## 4 · Warehouse

**❌ `02_native_baseline.sql` and `03_tuned.sql` erase the policy tags of step 10.** Their `CREATE OR REPLACE TABLE` drops column-level policy tags, and two of the tables they replace carry one: `toes_warehouse.review.r_desc` (made by `02`) and `toes_warehouse.orders_p.buyer_id` (made by `03`). `03` also replaces `order_items_p`, the base table of both materialised views. Rerunning step 4 as `warehouse/README.md` says silently undoes step 10.2, and nothing would flag it: the tags are not in Terraform. So for this test:

- `01`, `04`, `05`, `06` were run. `01` and `06` replaced the external tables with definitions identical to the live ones (same URIs and hive prefixes, no tags on external tables). `04` skipped both views (`IF NOT EXISTS`). `05`: 409,973 order lines, 1.14 lines per daily row, 2.47 per monthly row, as in `docs/warehouse-tuning.md`.
- `02` passed `--dry_run`; `03`'s dry run fails as expected, on the baseline tables deleted in step 9.2.
- `02` was run without its `review` statement, recreating the four baseline tables `orders`, `order_items`, `product`, `product_reviews` (none tagged). After the measurements below they were deleted again, as step 9.2 left them. `review.r_desc` was checked still tagged afterwards.

`warehouse/measure.sh`, bytes processed, cache off:

| Query | 2026-11-09 | `docs/warehouse-tuning.md` |
|---|---|---|
| Q1 untuned | 11,562,992 | 11,479,300 |
| Q1 tuned | 277,004 | 277,004 |
| Q1 on bronze (external) | 15,137,744 | |
| Q1 through `mv_daily_demand` | 10,033,828 | |
| Q2 untuned | 15,723,899 | 15,616,274 |
| Q2 tuned | 1,999,130 | 1,999,130 |
| Q3 untuned | 4,007,652 | 4,007,628 |
| Q3 tuned | 4,007,592 | 4,007,628 |

The tuned queries read the same bytes to the byte; the untuned ones about 0.7% more, as bronze has grown since. The cap still trips: `measure.sh warehouse/queries/q1_before.sql 1000000` → `Query exceeded limit for bytes billed: 1000000`.

## 5 · dbt

- `dbt source freshness`: 2 PASS (`extract_day_orders`, `extract_day_order_items`, fed by the DAG), 8 ERROR STALE (`orders`, `order_items`, `product`, `review`, `product_reviews`, `customer_shipping`, `shipping_details`, `clickstream`): Airbyte has not synced and the consumer has not run since their last loads.
- `dbt build --profiles-dir .`: `Done. PASS=51 WARN=1 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=52` in 19.7 s. The only warning is `ac7_no_unexplained_free_sale` (15).
- AC1 to AC7 as `docs/acceptance-criteria.md` says: AC1 to AC6 pass, AC7 warns on 15 lines.
- Row count of `fct_order_items` = `SUM(order_lines)` of `fct_daily_demand`: 210,574 = 210,574 before the DAG run of step 7, 211,072 = 211,072 after.
- The build is idempotent: the four counts and totals below were identical before and after it.

**Lineage, ⚠️.** The graph in `target/manifest.json` after `dbt docs generate` has three edges that `docs/lineage.md` (written on 2026-11-02) lacks: `bronze.extract_day_orders → stg_orders`, `bronze.extract_day_order_items → stg_order_items` (step 7) and `int_order_lines → fct_order_items` (2026-11-07). The Mermaid graph and the PNG both need them.

## 6 · Images

**`scripts/build_image.sh` fails on Docker 27.4** (BuildKit 0.17.3): `exporter option "rewrite-timestamp" conflicts with "unpack"`. It was run instead through a `docker-container` builder (BuildKit 0.34.2) selected with `BUILDX_BUILDER`, after `docker builder prune -af`.

**The tag of `transform/` on `main` is `39d88ca`, not `15c0437`**: `39d88ca` moved `models/gold/` to `models/marts/` and `_sources.yml` to `models/sources.yml`, with the same SQL. The image the DAG runs is still right, but `build_image.sh transform` from `main` builds a tag the registry does not have.

**❌ Rebuilt from a fresh clone, neither image has the registry's digest.**

| Image | Rebuilt here | Registry / docs |
|---|---|---|
| `toes-dbt`, from a worktree at `15c0437` | `sha256:6c001dba…` | `sha256:725454335d…`: `DIFFERENT` |
| `toes-ingestion`, from `main` (tag `f56c098`) | `sha256:eb60db1f…` | not in the registry; docs say `sha256:0715ca4d…` |

**Why.** Layer by layer against the registry's `toes-dbt:15c0437`: the base image layers and the `pip install` layer (189,816,621 bytes) are identical; the six small `COPY` layers differ, with the same files and the same bytes, and only their modification times differ. `rewrite-timestamp=true` only clamps times later than `SOURCE_DATE_EPOCH` (2026-11-07 17:21:57 UTC); older ones are kept. In the registry's image, files carry the times of the builder's working tree (2026-11-06 08:25:47 and 2026-11-07 15:01:57 UTC). In a fresh clone every file is newer than the epoch, so all are clamped, which gives another digest. **The build is reproducible on the machine that built it, not from a fresh clone**, which is what `docs/reproduce.md` promises. Building from `git archive` of the commit, or setting every input's time to `SOURCE_DATE_EPOCH` before the build, would make it hold on any machine; the images would then need one more push, and new digests in the DAG and the docs.

**Non-root, no secret ✅.** Both images run as `job` (`uid=10001`). `toes-dbt` holds no key file or secret variable (`/usr/lib/ssl/cert.pem` is the CA bundle; `GPG_KEY` is the Python image's public signing key). `toes-ingestion` holds the four files `.dockerignore` lets in, and `requirements.lock`.

## 7 · Orchestration

**⚠️ Airflow does not start on an Apple M4 with this Docker Desktop.** `airflow-init` exits with code 132 (illegal instruction) before writing a line. `python -X faulthandler -c "import airflow"` points at `cryptography`'s native module: its OpenSSL probes CPU features that the kernel of Docker Desktop (6.10) does not support on the M4. `OPENSSL_armcap=0` in `orchestration/.env` turns that probe off, and everything starts: `airflow-apiserver`, `-scheduler`, `-dag-processor`, `airflow-db`, `docker-proxy` up, health `healthy`. A newer Docker Desktop probably fixes it too; not tried.

`toes_daily` is listed, `airflow dags list-import-errors`: `No data found`.

**Run, then the same day again.** Unpausing created `scheduled__2026-11-09`, `RUN_DATE=2026-11-09`, so shop day 2026-10-01:

```text
orders: 242 rows for shop day 2026-10-01 (run 2026-11-09, lag 39 days) -> gs://…/bronze/extract_day/orders/order_date=2026-10-01/orders.parquet
order_items: 498 rows for shop day 2026-10-01 (run 2026-11-09, lag 39 days) -> gs://…/bronze/extract_day/order_items/order_date=2026-10-01/order_items.parquet
09:13:40  Done. PASS=51 WARN=1 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=52
```

Then `airflow tasks clear toes_daily -s 2026-11-09 -e 2026-11-09 --yes`: the three tasks ran again (`try=2`), all green, and gold is the same to the row:

| | Before the run | After run 1 | After run 2 |
|---|---|---|---|
| `fct_daily_demand` rows | 209,661 | 210,155 | 210,155 |
| `SUM(order_lines)` | 210,574 | 211,072 | 211,072 |
| `SUM(units_sold)` | 714,248 | 715,794 | 715,794 |
| `SUM(revenue)` | 20,181,089.95 | 20,224,759.91 | 20,224,759.91 |
| last `order_date` | 2026-09-29 | 2026-10-01 | 2026-10-01 |
| `fct_order_items` rows | 210,574 | 211,072 | 211,072 |
| `stg_orders` rows | 226,028 | 226,270 | 226,270 |
| `stg_order_items` rows | 414,853 | 415,351 | 415,351 |

`airflow dags trigger toes_daily` from the CLI created a run with no logical date, so with no `data_interval_start` for `RUN_DATE`; it was deleted before it started. From the CLI, pass `--logical-date`; the UI's Trigger fills it in.

**⚠️ Each member's simulator is a different shop.** All start from the same dump, then each load generator places its own orders under the same `order_id`s. Shop day 2026-09-20, for example, holds orders 223,859 to 224,099 on this machine and 223,906 to 224,142 in bronze. Run 1 was safe only because shop day 2026-10-01 here holds orders 226,615 to 226,856, all above the highest order in silver (226,427): gold now has one day from this machine's shop after days from Féliz's. **A run from another member's machine for a day already in bronze would overwrite it with a different shop, and its `order_id`s would collide with the Airbyte loads.** The DAG should run from one machine only, and the docs should say so.

**Back-fill dry run ✅.** `airflow backfill create --dag-id toes_daily --from-date 2026-10-26 --to-date 2026-10-29 --dry-run --max-active-runs 1` lists four runs, 2026-10-26 to 2026-10-29.

**⏳ Poison-row drill and alert.** Not run: the alert needs a GitHub token in `orchestration/.env`, not set up yet. To do: `poison_row.py add`, trigger, `dbt_build` red with gold not rebuilt, the issue assigned to the person on call, `remove`, rerun green.

## 8 · Terraform and CI

```text
$ terraform fmt -check -recursive        # no output
$ terraform validate
Success! The configuration is valid.
$ terraform init && terraform plan -lock=false
No changes. Your infrastructure matches the configuration.
```

`-lock=false` so that a read-only plan writes nothing to the state bucket. The `terraform` workflow is to be seen green on the PR that closes #126.

## 9 · FinOps

- Labels as `docs/costs.md` says: on the bucket, on the four datasets (`team`, `environment`, `layer`, `managed_by=terraform`) and on all 15 silver and gold tables (`owner`, `owner_since`, `managed_by=dbt`, `layer`). No table without labels.
- **No budget alert.** `gcloud billing budgets list --billing-account=0192F3-70E18D-2F5B30`: `SERVICE_DISABLED` (Cloud Billing Budget API), as `docs/costs.md` already says: it needs the teacher. The ledger was not updated.

## 10 · Security and governance

- AC3 green in every build: no personal column in gold.
- `review.r_desc` still carries its policy tag after this test (see step 4 for what would have removed it).
- ⏳ A tagged column queried from an account without Fine-Grained Reader: all five of us have the role, so it needs another account. `docs/runbooks/erasure.md` §5 "Prove it": not rerun.
- ⚠️ `toes_warehouse` grants us `READER` one by one (step 10.2), but the dataset still grants `WRITER` to the special group `projectWriters`, which includes every editor of the project, us included: the narrowing does not restrict us in practice. To check against `docs/governance.md`.

## 11 · Defence

⏳ Diagram in `docs/architecture.md` against what runs, video (#73), pitch (#74): not checked. #40: see step 0.

## What this test changed in the shared project

- `toes_bronze`: `bronze/extract_day/{orders,order_items}/order_date=2026-10-01/` (from this machine's shop), 4 files under `bronze/extract/orders/ingest_date=2026-11-09/` (orders 224,884 to 321,449, not read by dbt), 9 clickstream files under `emitted_date=2026-11-09/`, 1 dead letter. The extractor's cursor is at 321,449.
- `toes_silver`, `toes_gold`: rebuilt four times (two `dbt build`, two DAG runs), now including shop day 2026-10-01.
- `toes_bronze`: external tables replaced by `01` and `06` with identical definitions.
- `toes_warehouse`: four baseline tables created, measured, deleted again. Nothing else changed.
- Registry, Terraform state, IAM, policy tags: untouched. Nothing was pushed.

## What to fix

In order of risk for the defence:

1. **Push `toes-ingestion:f56c098`** from the machine that has it, so its digest is `sha256:0715ca4d…` again; otherwise the DAG runs nowhere else. (fefelbrn)
2. **`docs/reproduce.md` claims a rebuild from any machine gives the same digest; it does not.** Fix `scripts/build_image.sh` (build from `git archive`, or set input times to `SOURCE_DATE_EPOCH`), or state the limit. Also say that it needs a newer Docker than 27.4.
3. **Step 4 versus step 10:** warn in `warehouse/README.md` that `02` and `03` erase the policy tags of `review.r_desc` and `orders_p.buyer_id`, or reapply the tags after them.
4. **One machine runs the DAG:** say it in `docs/orchestration.md` and `presentation/02-lancer-le-projet.md`.
5. **#40 and #39:** each member opens and merges a reviewed PR; `Charlestng` invited.
6. Docs: the 3 broken links, `docs/lineage.md` and its PNG, `infra/iam.md`, `OPENSSL_armcap=0` for Apple M4 in `presentation/02-lancer-le-projet.md`, `--logical-date` when triggering from the CLI.
7. Finish this test: poison-row drill with the alert, tagged column refused, erasure "Prove it", diagram.
