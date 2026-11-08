# ADR-0008: Terraform state lives in a versioned Cloud Storage bucket of our own, made by hand

- **Status:** accepted
- **Date:** 2026-11-07
- **Author:** Féliz Luberne
- **Co-authors:** Côme Bonneviale, Nicolas Gilhodes
- **Lesson:** L08

## Context

Terraform keeps a state file: the map from each resource in our code to the real
object it manages in Google Cloud ([infra.md](../infra.md)). Every `plan` reads
it, every `apply` rewrites it. Whoever holds it can change the platform; whoever
loses it loses Terraform's memory of what it manages.

The facts that constrain where it goes:

- **Five people may apply**, and the brief wants the work to arrive through
  reviewed pull requests from all of us. A state on one laptop means only that
  laptop can apply.
- **No credentials in CI.** Service account keys are blocked by the organisation
  policy and we cannot create a service account ([infra/README.md](../../infra/README.md#ci)),
  so CI runs `init -backend=false` and never touches the state; `plan` and
  `apply` run on our machines, under our own logins.
- **The project is shared by the whole class** (`data-engineering-i2`). We can
  create buckets in it, but we cannot set project-level IAM.
- **The state is small and changes rarely**: 49,790 bytes after the 25 access
  grants, five versions written between 2026-11-06 and 2026-11-07 (read with
  `gcloud storage ls -a`).
- **It holds no secret today**: bucket and dataset attributes and our five email
  addresses. It would hold one the day someone declares a key or a password,
  which is why ex. 2 of lesson 8 blocked a `google_service_account_key`.

## Options considered

| Option | Buys you | Costs you |
|---|---|---|
| **Local state** (`terraform.tfstate` on a laptop) | Nothing to set up | One laptop holds the only copy; nobody else can apply; no lock, so two applies from two copies diverge silently; a lost laptop loses it |
| **A Cloud Storage bucket (ours)** | Shared by the five of us, versioned (every apply keeps the previous state), locked during an apply (a `default.tflock` object), in the same project and region as what it describes, at no measurable cost | A bucket Terraform cannot manage itself, so made by hand; its access is whatever the project gives, which here is the whole class |
| **Terraform Cloud (HCP)** | Locking, run history and policy checks, managed; remote runs | An account each; our state on somebody else's platform; a second set of credentials to Google Cloud for remote runs, which is exactly the key we cannot create |

## Criteria

- **Several people can apply, one at a time.** Local fails; the bucket and
  Terraform Cloud both lock.
- **A bad apply or a deleted file can be undone.** The bucket keeps every version;
  local keeps one `.backup`.
- **No new credentials.** The bucket uses the login we already have; Terraform
  Cloud would need one more account each and, for remote runs, a key.
- **Cost and setup.** The bucket is one `gcloud` command and costs fractions of a
  cent; Terraform Cloud is free at our size but is another platform to learn and
  to defend.

## Decision

State lives in `gs://data-engineering-i2-toes-tfstate`, prefix `toes/platform`,
declared in the `backend "gcs"` block of
[`versions.tf`](../../infra/terraform/versions.tf). The bucket was made by hand
on 2026-11-06 (europe-west1, uniform bucket-level access, public access
prevention enforced, object versioning on) and is the one resource outside
Terraform on purpose.

## Who can read that bucket

Read with `gcloud storage buckets get-iam-policy` on 2026-11-07: only the
defaults Google Cloud adds to a new bucket.

| Principal | Role | So |
|---|---|---|
| Owners and editors of `data-engineering-i2` | `legacyBucketOwner`, `legacyObjectOwner` | read, overwrite and delete the state, and remove the lock |
| Viewers of `data-engineering-i2` | `legacyBucketReader`, `legacyObjectReader` | read the state |

The project is the whole class, so **every student can read our state, and every
editor can overwrite or delete it**, not only the five of us. The same holds for
bronze ([infra/iam.md](../../infra/iam.md)). It is acceptable today only because
the state holds no secret. The fix is step 10: grant the five of us on the
bucket by name, as `iam.tf` already does for bronze, then remove the project-wide
bindings, which needs a project administrator.

## What happens if somebody deletes the state file

Terraform does not notice that the platform still exists: it notices that its
memory is empty. The next `plan` would propose to create all 30 resources. The
apply would fail on the bucket and the four datasets with "already exists", and
the 25 grants, which refer to them, would not even be tried. Nothing is
destroyed, but nothing can be applied either until the state is back, and the
plan, read carelessly, looks like an empty project.

What we would do instead of applying:

1. **Restore the last version.** Versioning keeps the deleted object as a
   noncurrent version:
   ```bash
   gcloud storage ls -a gs://data-engineering-i2-toes-tfstate/toes/platform/default.tfstate
   gcloud storage cp "gs://data-engineering-i2-toes-tfstate/toes/platform/default.tfstate#<generation>" \
     gs://data-engineering-i2-toes-tfstate/toes/platform/default.tfstate
   terraform plan   # must say No changes
   ```
2. **If the versions are gone too** (bucket deleted: soft delete keeps it 7 days,
   then nothing), re-adopt: the `import` blocks of [`imports.tf`](../../infra/terraform/imports.tf)
   bring back the bucket and datasets, and the 25 grants need one `import` block
   each, keyed like `projects/data-engineering-i2/datasets/toes_gold/roles/bigquery.dataEditor/user:…`.
   About an hour of work, and the reason the import blocks stay in the code.

## Consequences

- **Easier:** any of the five of us can plan and apply from any machine with
  `gcloud auth application-default login`; a second apply waits on the lock
  instead of corrupting the state; every apply leaves a version to roll back to.
- **Harder:** the state bucket is outside the code, so this ADR and
  [infra.md](../infra.md) are its only description. If it is changed by hand,
  nothing will say so.
- **Watch:**
  - **Noncurrent versions are never deleted.** Every apply adds a state version
    and every plan a lock object: 25 objects, 129 KiB on 2026-11-07. Negligible
    now; add a lifecycle rule keeping the last 20 noncurrent versions if it ever
    reaches megabytes.
  - **A stuck lock** after a crashed apply: `terraform force-unlock <id>`, only
    after checking that nobody else is applying.
- **What would change our mind:**
  - **The state holds a secret** (a key, a password, a token): the bucket must be
    readable by the five of us only, before that apply, not after.
  - **Applies move to CI**, once a service account and Workload Identity
    Federation exist: the state stays in the bucket, but the CI identity becomes
    its main writer and our personal write access can go.
  - **Several environments or teams**: one prefix per environment in the same
    bucket, or Terraform Cloud if we need policy checks before an apply.
