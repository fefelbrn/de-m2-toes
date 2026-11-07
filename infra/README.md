# Infrastructure

Our Google Cloud resources, declared as code in [`terraform/`](terraform/).
From step 8 on, changes go through a pull request, not the console.
Why each resource exists, the drift we caused and caught, and where state lives:
[docs/infra.md](../docs/infra.md) and [ADR-0008](../docs/adr/0008-remote-state.md).
This page is the how-to.

## What Terraform manages

| Resource | Terraform address | Created by hand on |
|---|---|---|
| Bucket `gs://data-engineering-i2-toes-futcn` (bronze landing, lifecycle rules of [`lifecycle.json`](lifecycle.json)) | `google_storage_bucket.bronze` | 2026-10-20 |
| Dataset `toes_bronze` | `google_bigquery_dataset.bronze` | 2026-10-30 |
| Dataset `toes_warehouse` | `google_bigquery_dataset.warehouse` | 2026-10-30 |
| Dataset `toes_silver` | `google_bigquery_dataset.silver` | 2026-11-02 |
| Dataset `toes_gold` | `google_bigquery_dataset.gold` | 2026-11-02 |

[`iam.tf`](terraform/iam.tf) adds, on top, 25 resource-level grants for the five
of us (bucket `objectAdmin`, dataset `dataEditor`), created on 2026-11-07.

The bucket and the datasets were **imported**, not recreated: the `import` blocks in
[`imports.tf`](terraform/imports.tf) adopted them on 2026-11-06
(`5 imported, 0 added, 0 changed, 0 destroyed`), and the next `terraform plan`
said *No changes*. Every resource has `prevent_destroy = true`: a `destroy`, or a
rename that Terraform would treat as destroy-and-create, fails at plan time.

- **State** is remote, in `gs://data-engineering-i2-toes-tfstate/toes/platform/`
  (versioned bucket; GCS locks the state during an apply).
- **Provider** `hashicorp/google` is pinned to `~> 8.9`; the exact version
  (8.10.0) and its checksums are in the committed `.terraform.lock.hcl`.

### Not in Terraform, and why

- **No service account.** The brief asks for one to be imported; none exists,
  and we cannot create one (`iam.serviceAccounts.create` is denied, see
  [`iam.md`](iam.md)) nor list them (`iam.serviceAccounts.list` is denied).
- **`toes_ugo_feliz_thomas_warehouse`** is left out: it is an L01 exercise
  dataset, older than the others, and nothing in the pipeline reads it.
- **Dataset access entries** are left out of the code on purpose, so Terraform
  keeps the current ones. Import showed that each dataset has
  `fluberne@albertschool.com` as `OWNER`, beside the project groups: one
  person owns our data. Step 10 manages access in code.

## Working with it

```bash
cd infra/terraform
terraform init                      # once per machine
terraform plan -out=change.tfplan   # read it, show it in the PR
terraform apply change.tfplan       # applies exactly the plan you read
rm change.tfplan
```

A config generated with `terraform plan -generate-config-out` is a draft: for
our datasets it wrote `default_table_expiration_ms = 0`, which the provider
rejects (minimum one hour). Remove such lines, and keep only what is not a default.

## CI

[`.github/workflows/terraform.yml`](../.github/workflows/terraform.yml) runs on
every pull request that touches `infra/terraform/`:

1. `terraform fmt -check -diff -recursive`: fails if a file is not formatted, and shows the diff.
2. `terraform init -backend=false`: installs the pinned provider, without touching the state.
3. `terraform validate`: syntax, types and references.

Shown failing on purpose in PR #100: an attribute misaligned in `main.tf`
turned the check red, with the line to fix in the log
([red run](https://github.com/fefelbrn/de-M2-toes/actions/runs/42216638050)),
and `terraform fmt` turned it green again
([green run](https://github.com/fefelbrn/de-M2-toes/actions/runs/42216856872)).

| Red: the misaligned line fails `fmt` | Green: `terraform fmt` fixed it |
|---|---|
| ![PR #100 with the check failing](../docs/img/8.2/pr-red.png) | ![PR #100 with the check passing](../docs/img/8.2/pr-green.png) |
| ![Failed run, Terraform exited with code 3](../docs/img/8.2/run-red.png) | ![Successful run](../docs/img/8.2/run-green.png) |

What it does **not** do:

- **No `terraform plan` in CI.** A plan reads Google Cloud, so the runner would
  need credentials: service account keys are blocked by the organisation policy,
  and Workload Identity Federation needs a service account we cannot create.
  Plans are run by hand and pasted in the PR.
- **It does not block the merge.** Making the check required needs branch
  protection, which GitHub refuses on a private repository on the free plan
  (HTTP 403). The check is visible on the PR; the reviewer must not merge on red.
- **It does not catch drift**, a change made in the console: `validate` never
  reads Google Cloud. That is step 8.3.
