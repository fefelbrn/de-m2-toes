# Infrastructure as code

Lesson 8 opened with a question: could we rebuild this platform in a new project,
today? Since step 8 the answer is a directory, [`infra/terraform/`](../infra/terraform/),
and this page says what is in it, what is not, and why each piece exists.
How to run Terraform and what the CI checks: [infra/README.md](../infra/README.md).

## Why each resource exists

| Resource | Why it exists | Made by hand? |
|---|---|---|
| `google_storage_bucket.bronze` (`gs://data-engineering-i2-toes-futcn`) | The landing zone from L02: every file Airbyte and the extractor bring in, kept as it arrived; lifecycle rules move `bronze/` to Nearline at 30 days, Coldline at 90, Archive at 365 ([lifecycle.json](../infra/lifecycle.json)) | no, adopted (made 2026-10-20) |
| `google_bigquery_dataset.bronze` (`toes_bronze`) | External tables over the bucket, so bronze can be queried without loading it (L04) | no, adopted (made 2026-10-30) |
| `google_bigquery_dataset.warehouse` (`toes_warehouse`) | The working set as native tables, partitioned by month, with the materialised views; queries capped at 1 GiB ([warehouse-tuning.md](warehouse-tuning.md)) | no, adopted (made 2026-10-30) |
| `google_bigquery_dataset.silver` (`toes_silver`) | dbt staging and intermediate models: deduplicated, typed, one row per key (L05) | no, adopted (made 2026-11-02) |
| `google_bigquery_dataset.gold` (`toes_gold`) | dbt marts the business reads, `fct_daily_demand` first (L05) | no, adopted (made 2026-11-02) |
| `google_storage_bucket_iam_member.bronze_members` (×5) | Each of the five of us can land and replay loads in bronze (`roles/storage.objectAdmin`). The pipeline runs under our own accounts, so these are its grants | no, created by Terraform on 2026-11-07 |
| `google_bigquery_dataset_iam_member.members` (×20) | Each of us can load bronze tables and build silver and gold with dbt (`roles/bigquery.dataEditor` on each of the four datasets) | no, created by Terraform on 2026-11-07 |
| The state bucket `gs://data-engineering-i2-toes-tfstate` | Holds Terraform's state; it cannot manage itself, since the state that would describe it lives inside it ([ADR-0008](adr/0008-remote-state.md)) | **yes, once**, on 2026-11-06: europe-west1, uniform access, public access prevented, versioning on |

All five adopted resources carry `prevent_destroy = true`, and the bucket keeps
`force_destroy = false`: a `terraform destroy`, or a rename that Terraform would
turn into destroy-and-create, fails at plan time instead of emptying bronze.

## What is not in Terraform, and why

| Not declared | Why |
|---|---|
| A service account | The brief expects the one from lesson 2. There is none: our accounts are denied `iam.serviceAccounts.create` and even `iam.serviceAccounts.list`, so nothing could be imported ([infra/iam.md](../infra/iam.md)). The pipeline runs on our personal credentials instead, hence the 25 member grants above. |
| Project-level IAM bindings | Our project does not grant the role that sets them, by design (lesson 10). The project-wide defaults stay: every editor of `data-engineering-i2`, the whole class, can still write to our bucket and datasets. The named grants above are what lets step 10 remove those defaults without locking us out. |
| The access entries already on each dataset | Left out of `google_bigquery_dataset` on purpose, so Terraform keeps them. Import showed that each dataset has `fluberne@albertschool.com` as `OWNER`, beside the project groups: one person owns our data. For step 10. |
| The `toes` image registry planned in step 6.3 | It does not exist: we cannot create a registry, and the request to the teacher has not been sent. Our images live in the class registry `dataeng`, which is not ours to declare. |
| `toes_ugo_feliz_thomas_warehouse` | A dataset from the L01 exercise, older than the others; nothing in the pipeline reads it. |

## A drift we caused and caught

On 2026-11-06, on branch `step8/8.3-drift`, we changed something the code
describes, the way a hurried colleague would, from outside Terraform: the
Nearline rule of the bronze bucket, from 30 to 45 days.

```bash
gcloud storage buckets update gs://data-engineering-i2-toes-futcn --lifecycle-file=/tmp/drift-lifecycle.json
terraform plan -no-color | tee drift-plan.txt
```

Prediction, written before the plan: one resource updated in place, the bucket,
45 going back to 30, nothing on the datasets. The plan
([full output](evidence/8.3/drift-plan.txt)):

```text
  # google_storage_bucket.bronze will be updated in-place
  ~ resource "google_storage_bucket" "bronze" {
        id                          = "data-engineering-i2-toes-futcn"
        name                        = "data-engineering-i2-toes-futcn"
        # (18 unchanged attributes hidden)

      ~ lifecycle_rule {
          - condition {
              - age                                     = 45 -> null
              - days_since_custom_time                  = 0 -> null
              - days_since_noncurrent_time              = 0 -> null
              - matches_prefix                          = [
                  - "bronze/",
                ] -> null
              - matches_storage_class                   = [] -> null
              - matches_suffix                          = [] -> null
              - num_newer_versions                      = 0 -> null
              - send_age_if_zero                        = false -> null
              - send_days_since_custom_time_if_zero     = false -> null
              - send_days_since_noncurrent_time_if_zero = false -> null
              - send_num_newer_versions_if_zero         = false -> null
              - size_above_bytes                        = 0 -> null
              - size_below_bytes                        = 0 -> null
              - with_state                              = "ANY" -> null
                # (3 unchanged attributes hidden)
            }
          + condition {
              + age                    = 30
              + matches_prefix         = [
                  + "bronze/",
                ]
              + matches_storage_class  = []
              + matches_suffix         = []
              + with_state             = (known after apply)
                # (3 unchanged attributes hidden)
            }

            # (1 unchanged block hidden)
        }

        # (4 unchanged blocks hidden)
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

The prediction held. How to read it: Terraform never says "drift". It treats
the code as the truth and the real bucket as a deviation, so it proposes to
replace the whole condition block; the only real change is `age` 45 → 30, and
the rows of zeros are defaults it prints when it drops a block.

**We overwrote.** The 45-day rule was our own test with no reason behind it,
while 30 days is the decision argued in L02 and written in `lifecycle.json`.
`terraform apply` of the saved plan gave `0 added, 1 changed, 0 destroyed`
([output](evidence/8.3/drift-apply.txt)), `gcloud storage buckets describe`
read Nearline 30, Coldline 90, Archive 365 again, and the next plan said
*No changes* ([output](evidence/8.3/drift-after.txt)).

**Had it been an emergency fix during an incident, we would have adopted it**:
write 45 into `main.tf`, open a pull request that says who changed it, when and
why, and check that the plan is empty after the merge. Overwriting a fix
silently, at the next apply of somebody's unrelated change, would undo the
incident's remedy with nobody noticing; an untidy configuration is the smaller
harm. The rule we keep: whoever touches the console during an incident opens
the pull request the same day.

What the drift taught us, and lesson 8's exercise had shown first: Terraform only
sees what the code describes. A label added by hand to the bucket leaves the plan
empty, because our code declares no labels (it shows only under
`terraform plan -refresh-only`). The same holds for the dataset access entries
we left out. A plan that says *No changes* means "nothing we declared has
moved", not "nobody touched anything".

## Done-when check, 2026-11-07

| Brief | Where it stands |
|---|---|
| `terraform plan` prints no changes against the real project | yes, after the import, after the drift, and after the 25 grants |
| State in a versioned bucket, no state file in git history | yes; `git log --all -- '*.tfstate'` finds nothing |
| Provider pinned, lock file committed | `~> 8.9`, locked at 8.10.0 |
| A pull request shows fmt and validate running and passing | PR #100, red on purpose then green ([infra/README.md](../infra/README.md#ci)) |
| A drift caused, caught, decided on and written up | this page |
| Every resource has a line saying why it exists | the table above |
| ADR on where state lives | [ADR-0008](adr/0008-remote-state.md) |
