# Costs

The monthly cost of what the platform holds, from published list prices. This
file grows every lesson; by lesson 9 it is the input to the FinOps work.

## Prices used

Read on **2026-10-20** from https://cloud.google.com/storage/pricing, for a
regional bucket (europe-west1), in USD.

| Item | Price | Source |
|---|---|---|
| Standard storage | $0.020 per GiB per month | Course material for europe-west1. The pricing page shows regional storage prices only in a region selector; **to confirm by selecting "Belgium (europe-west1)"** |
| Nearline, Coldline, Archive storage | $0.010, $0.004, $0.0012 per GiB per month | **Not read today**; to confirm on the same selector |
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
| `environment` | `prod` | This is the pipeline that runs every day. Our personal exercise resources in the same project are `dev`, or unlabelled, and must never be read as part of it |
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
  `toes_gold` does not reach the query that scans it. Over the 30 days to
  2026-11-07, our own jobs (`INFORMATION_SCHEMA.JOBS_BY_USER`, one member's
  view only) billed **24.1 GiB in 2,186 jobs; none carries `team`**. 1,628 carry
  `dbt_invocation_id`, which dbt adds to every job: it says which run, not whose.
  Analysis, our largest unit, is therefore the one we cannot attribute by label.
- **dbt tables carry an older convention.** Since step 5.2,
  [`dbt_project.yml`](../transform/dbt_project.yml) labels every table with
  `owner`, `owner_since`, `managed_by: dbt` and `layer`, but not `team` or
  `environment`. To align, and to label dbt's jobs too.
- **Resources we made by hand outside the pipeline**: `toes_ugo_feliz_thomas_warehouse`
  (L01 dataset, no labels) and each member's exercise buckets and
  datasets. They are not in Terraform, so they stay unlabelled until someone
  deletes or adopts them.
- **What the class shares** (the image registry `dataeng`, the project itself)
  is not ours to label.
