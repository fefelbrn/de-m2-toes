# Costs

The monthly cost of what the platform holds, from published list prices. This
file grows every lesson; by lesson 9 it is the input to the FinOps work.

## Prices used

Read on **2026-10-20** from https://cloud.google.com/storage/pricing, for a
regional bucket (europe-west1), in USD.

| Item | Price | Source |
|---|---|---|
| Standard storage | $0.020 per GiB per month | Course material on 2026-10-20; **confirmed on 2026-11-07** on the pricing page, region Belgium (europe-west1): $0.000027397 per GiB-hour × 730 h |
| Nearline, Coldline, Archive storage | $0.010, $0.004, $0.0012 per GiB per month | **Read on 2026-11-07**, same selector ($0.000013699, $0.000005479, $0.000001644 per GiB-hour × 730 h) |
| Class A operations (writes, lists), Standard | $0.005 per 1,000 | Pricing page, 2026-10-20 |
| Class B operations (reads), Standard | $0.0004 per 1,000 | Pricing page, 2026-10-20 |
| Retrieval, Nearline / Coldline / Archive | $0.01 / $0.02 / $0.05 per GiB read | Pricing page, 2026-10-20 |
| Minimum storage duration, Nearline / Coldline / Archive | 30 / 90 / 365 days | Pricing page, 2026-10-20 |

## L02: the bronze bucket

| What | Quantity | Cost |
|---|---|---|
| Storage | 54,063,123 bytes = 0.0504 GiB, Standard | 0.0504 × $0.020 = **$0.0010 a month** |
| Writes for one load | 25 objects = 25 Class A operations | 25 / 1,000 × $0.005 = **$0.000125 per load** |
| Reads | Pipelines read bronze when silver is rebuilt: 25 Class B operations per full rebuild | $0.00001 per rebuild |

**Total today: about $0.001 a month**, plus a fraction of a cent per load. The
first landing was done twice (once in snappy, once in zstd), so 50 writes were
billed, about $0.00025.

The lifecycle policy ([infra/lifecycle.json](../infra/lifecycle.json)) moves
bronze to Nearline after 30 days. At this size that saves nothing measurable,
and every rebuild of silver from data older than 30 days pays the Nearline
retrieval fee ($0.01 per GiB read).

## If the data were a hundred times larger

| What | Today | ×100 |
|---|---|---|
| One load | 51.6 MiB | 5.0 GiB |
| Storage of one load | $0.001 a month | $0.10 a month |
| A full export every day for a month | 1.5 GiB, $0.03 a month | 151 GiB, **$3.02 a month**, growing every month |
| Writes per load | 25 | 25: one file per table per load, whatever its size |

At a hundred times the size, **storage of repeated full copies** becomes the
cost, while operations stay flat because the layout writes one file per table
per load. That is the argument for lesson 3 landing changes instead of full
copies, and for the lifecycle policy, which moves the older copies to cheaper
classes.

## L09: labels

So that a line on the bill can be traced to a team, a layer and a way of
changing it. Four keys, agreed before typing them; a fifth would be one people
start leaving out.

| Key | Values | Why it exists |
|---|---|---|
| `team` | `toes` | Who to ask about a line on the bill. The project is shared by the whole class: without it, our spend and another group's look the same |
| `environment` | `prod` | This is the pipeline that runs every day. A test or a throwaway copy would be `dev`, and must never be read as part of it |
| `layer` | `bronze`, `silver`, `gold`, `warehouse`, `state` | Which stage of the pipeline costs: the first question we would ask of any increase |
| `managed_by` | `terraform`, `dbt`, `hand` | How to change the resource: by a pull request on `infra/terraform/`, by a dbt model, or by hand (and then it must be written down in [infra.md](infra.md)) |

Values follow Google Cloud's rules: lower case, digits, `-` and `_` only.

### How it is applied

Through Terraform, not the console. `team`, `environment` and `managed_by` are
set once, as `default_labels` in the provider block of
[`versions.tf`](../infra/terraform/versions.tf), so every resource that accepts
labels gets them, including any resource added later. Only `layer` differs, and
each resource in [`main.tf`](../infra/terraform/main.tf) sets it.

| Resource | Labels | How |
|---|---|---|
| Bucket `data-engineering-i2-toes-futcn` | `toes` / `prod` / `bronze` / `terraform` | Terraform, applied 2026-11-07 15:15:39 UTC (`0 added, 5 changed, 0 destroyed`, then *No changes*) |
| Datasets `toes_bronze`, `toes_silver`, `toes_gold`, `toes_warehouse` | `toes` / `prod` / their layer / `terraform` | Terraform, same apply |
| State bucket `data-engineering-i2-toes-tfstate` | `toes` / `prod` / `state` / `hand` | `gcloud storage buckets update --update-labels`, 2026-11-07 15:18:04 UTC: Terraform cannot manage the bucket that holds its own state ([ADR-0008](adr/0008-remote-state.md)) |
| The 25 access grants of [`iam.tf`](../infra/terraform/iam.tf) | none | `google_*_iam_member` resources accept no labels. A grant is not billed, so nothing is lost |

### What is already unattributable

**Labels only apply from the moment they are set.** Google Cloud does not
relabel the past: every cost before 2026-11-07 15:15 UTC carries no label at
all, from the first landing in bronze (2026-10-20) to the last dbt build. That
is the whole history of the project.

And labelling every resource still leaves most of our spend unattributed:

- **Queries are billed to the job, not to the dataset they read.** A label on
  `toes_gold` does not reach the query that scans it. Over the 30 days before
  the labels (to 2026-11-07 15:15 UTC), the jobs that read or wrote our four
  datasets (`INFORMATION_SCHEMA.JOBS`) billed **16.2 GiB in 1,260 jobs; none
  carries `team`**. 1,147 carry `dbt_invocation_id`, which dbt adds to every
  job: it says which run, not whose.
  Analysis, our largest unit, is therefore the one we cannot attribute by label.
- **dbt tables carry an older convention.** Since step 5.2,
  [`dbt_project.yml`](../transform/dbt_project.yml) labels every table with
  `owner`, `owner_since`, `managed_by: dbt` and `layer`, but not `team` or
  `environment`. To align, and to label dbt's jobs too.
- **What the class shares** (the image registry `dataeng`, the project itself)
  is not ours to label.

## L09: the budget alert

**There is none we can set, and none we can see.** On 2026-11-07,
`gcloud billing budgets list --billing-account=0192F3-70E18D-2F5B30` was refused
twice over: our accounts have no access to the billing account that pays for
`data-engineering-i2`, and the Budget API is not enabled on the project. Budgets
belong to the billing account, which the teacher holds. We are asking the
teacher for a threshold on the project and for the name of the person it
reaches; until the answer comes, **no alert reaches any of us**, and this section says so rather
than describing a budget we have not seen.

**What a budget does not do: it does not stop anything.** It sends an e-mail when
spend crosses a threshold, a day or so after the spend, and the project can go
past 100 % by any amount. The one thing in our pipeline that does stop spend is
`maximum_bytes_billed: 1073741824` in [`transform/profiles.yml`](../transform/profiles.yml)
(and the same 1 GiB cap in `warehouse/measure.sh`): BigQuery refuses any dbt
query that would bill more than 1 GiB, so a runaway query breaks the pipeline
instead of the bill.

## L09: our largest cost, and its shape

No billing export is visible to our accounts, so we used
`INFORMATION_SCHEMA.JOBS` (the whole project, region europe-west1), keeping the
jobs that read or write one of our four datasets. Read on 2026-11-07.

**The largest cost is BigQuery analysis** (SKU: on-demand analysis, billed per
byte scanned). Over the same 30 days the platform *stores* about 0.18 GiB in
BigQuery and 0.36 GiB in the bucket (388,046,327 bytes, `gcloud storage du`); it *scanned and was billed* 17.3 GiB.

| Day | Jobs | GiB billed |
|---|---|---|
| 2026-10-20 | 63 | 0.90 |
| 2026-10-23 | 5 | 0.22 |
| 2026-10-26 | 2 | 0.01 |
| 2026-10-30 | 34 | 0.42 |
| 2026-11-02 | 316 | 5.35 |
| 2026-11-04 | 910 | 10.39 |
| every other day from 2026-10-09 to 2026-11-06 | 0 | 0 |

**Shape: spikes.** Nothing on 24 days out of 30, then spikes on the days we
worked: 2026-11-02 (dbt built for the first time) and 2026-11-04 (the Airflow
week: scheduled runs, the quality-gate drill, a four-day back-fill). The DAG only
runs while a laptop runs Airflow, so the cost follows our sessions, not the
calendar. The view returns only the six days with jobs: read as rows, they look
like six busy days in a row; the table above puts back the 24 empty ones.

**What makes it larger than the data:** BigQuery bills every query at least
10 MiB. One full `dbt build` (2026-11-04 20:36 UTC) processed 342 MiB and was
billed 1,020 MiB, three times as much: its 71 test queries read on average 2 MiB
each, and 67 of them were billed the 10 MiB minimum. The tests were 79 % of a
build's bill.

Inside the free tier, all of this is probably zero in money; we report units,
in which the shape shows long before it would on an invoice.

## L09: one optimisation, measured

Three options, from the figures above:

| | Option | Expected | Effort | Chosen? |
|---|---|---|---|---|
| **A** | Group the tests: one query per model for all its `not_null` and `unique` checks, instead of one per column and rule | the largest line, test queries, mostly paid at the 10 MiB minimum | medium: a generic test and four `schema.yml` | **yes**: it attacks the largest cost, and the before and after are one query in `JOBS` |
| **B** | Delete the four untuned baseline tables of step 4 from `toes_warehouse` | 40 % of the dataset's storage | low | **yes**: it attacks the other unit, storage, nobody had read them since 2026-10-30, and the scripts can recreate them |
| **C** | Build `int_order_lines` incrementally (157 MiB per build, the largest model) | 157 → about 10 MiB per build | high | **no**: [ADR-0007](adr/0007-idempotency.md) chose full rebuilds and set the threshold for going incremental at 1 minute or 10 GB; we are at 157 MiB |

### A · one `row_checks` test per model

| What we measured | MiB billed by one full `dbt build`, from `INFORMATION_SCHEMA.JOBS` by `dbt_invocation_id` |
|---|---|
| Before, 2026-11-07 15:36 UTC (`f9097c33`) | **85 jobs, 71 test queries, 389.8 MiB processed, 1,020 MiB billed** |
| The change | [`tests/generic/row_checks.sql`](../transform/tests/generic/row_checks.sql): every `not_null` and `unique` check of a model in one scan, `countif(col is null)` and `count(col) - count(distinct col)`, one failing row per broken check. 53 tests on 14 models became 14 (commit `85137f1`) |
| After, 2026-11-07 15:44 UTC (`64541056`), same data | **47 jobs, 33 test queries, 355.2 MiB processed, 753 MiB billed** |
| Saving | **−267 MiB per build (−26 %)**; on the grouped checks alone, about 440 → 173 MiB (−61 %) |

**The prediction was wrong, and why.** We predicted about 640 MiB, counting
10 MiB per removed query and 10 MiB per new one. Two things we had not counted:
the `row_checks` on staging **views** (`stg_orders`, `stg_order_items`) are billed
20 MiB, because testing a view rereads the bronze tables behind it; and the 19
tests we did not touch (relationships, accepted values, acceptance tests) are
now most of the bill, 370 MiB, of which **160 MiB for the seven tests on
`fct_daily_demand`**. That is the next lever.

**What would have told us we were wrong:** a grouped test that lets through what
a separate test would have caught. We checked it the same day with the poison
row of step 7.3 (a line with a null `p_id`): `FAIL 2 row_checks_stg_order_items_…`
(`p_id` and `order_line_id`), `ERROR=1 SKIP=18`, and `int_order_lines`,
`dim_date` and `fct_daily_demand` were not rebuilt. The gate still locks
([orchestration.md](orchestration.md#quality-gate)). The cost we accept: a
failure now says `row_checks` on a model; the column is in the test's rows, not
in its name.

**In the scheduled pipeline since 2026-11-08.** Both builds above ran from our
machines. Until 2026-11-08 the DAG ran `toes-dbt:f56c098`, built before the
change; it now runs `toes-dbt:15c0437`, which has the grouped tests (and
`fct_order_items`): one build in that image, `PASS=51 WARN=1 TOTAL=52`.

### B · drop the untuned copies in `toes_warehouse`

| What we measured | Size of `toes_warehouse`, from `__TABLES__` |
|---|---|
| Before, 2026-11-07 | **11 tables, 247.41 MiB** |
| The change | `bq rm` of `orders`, `order_items`, `product`, `product_reviews`: the untuned baselines of step 4, each with a tuned twin kept (`orders_p`, `order_items_p`, `product_c`, `product_reviews_c`). Last read 2026-10-30 12:52, by one of us, according to `JOBS` over 180 days; nothing in dbt, the DAG or ingestion reads them |
| After, 2026-11-07, same query | **7 tables, 149.69 MiB: −97.72 MiB (−39.5 %)** |

**What would tell us we were wrong:** a query failing in the next 30 days with
`Not found: Table toes_warehouse.order_items` (or one of the other three):
`JOBS` shows what ran, not what someone meant to run. Within seven days the
tables come back from time travel; after that, `warehouse/02_native_baseline.sql`
rebuilds them from bronze. The runbook query that used `order_items` now reads
`order_items_p`.

**In money:** at $7.50 per TiB beyond the free tier (read 2026-11-07), A saves
267 MiB per build, about $0.0019; at one build a day, about $0.06 a month. B
saves 0.095 GiB of active storage at $0.020 per GiB-month, about $0.002 a month.
Both are inside the free tiers today, so the bill does not move: the units do.

## L09: the ledger

One row per resource we own. Prices read by hand on **2026-11-07** from the
Google Cloud pricing pages, region Belgium (europe-west1), in USD; the pages give
them per GiB-hour, converted at 730 hours a month. Quantities measured on
2026-11-07. Until this week nothing carried a label, so we could not be sure the
list was complete; now every row but the images carries `team=toes`.

| Resource | What drives its cost | Unit price | Quantity, 2026-11-07 | Estimate, a month |
|---|---|---|---|---|
| Bucket `data-engineering-i2-toes-futcn` (bronze) | Bytes stored, Standard for 30 days, then Nearline, Coldline, Archive by the lifecycle rules; one Class A write per file landed | $0.020 per GiB-month (Standard); $0.005 per 1,000 Class A | 0.361 GiB (388,046,327 bytes) | **$0.0072** (all Standard: an upper bound) |
| Dataset `toes_bronze` | Nothing: external tables, the bytes are in the bucket. Its queries count under analysis | – | 0 bytes stored | $0 |
| Dataset `toes_silver` | Active logical storage | $0.020 per GiB-month; first 10 GiB free | 0.021 GiB | $0.0004 |
| Dataset `toes_gold` | Active logical storage | same | 0.016 GiB | $0.0003 |
| Dataset `toes_warehouse` | Active logical storage | same | 0.146 GiB (after step 9.2's deletion) | $0.0029 |
| State bucket `data-engineering-i2-toes-tfstate` | Bytes stored, every noncurrent version kept | $0.020 per GiB-month | 57,706 bytes | ≈ $0 |
| Images `toes-dbt`, `toes-ingestion` in the class registry `dataeng` | Bytes stored, every pushed tag kept | $0.10 per GiB-month above 0.5 GiB free | 5 images listed, 0.91 GiB if no layer were shared (an upper bound) | **$0.091** at most |
| BigQuery analysis: the daily `dbt build` | Bytes billed per query, at least 10 MiB each | $7.50 per TiB above 1 TiB free | 753 MiB per build; 22.1 GiB a month at one build a day | **$0.16** if outside the free tier |
| **Total** | | | | **about $0.26 a month at list price; $0 inside the free tiers** |

**What the ledger shows:**

- **The images are our largest stored resource**, 0.91 GiB against 0.54 GiB of
  data, and the one with no label: they live in the class's registry, so
  `team=toes` cannot be set on them. Every pushed tag stays (6.3's retention
  deletion is still blocked), so the line grows with every release.
- **Analysis is the largest line in money as soon as the free tier is gone**,
  and it scales with how often the DAG runs, not with how much data arrives.
- **The free tiers are per billing account, not per group.** The 1 TiB of
  queries, 10 GiB of BigQuery storage and 0.5 GiB of Artifact Registry are shared
  by every group of the class, on the teacher's billing account. "$0" is true of
  the class as a whole only while the class stays under them, which we cannot
  see.
