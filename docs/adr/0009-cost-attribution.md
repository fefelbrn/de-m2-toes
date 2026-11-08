# ADR-0009: Spend is attributed by labels on every resource, set through Terraform, in a project we share

- **Status:** accepted
- **Date:** 2026-11-07
- **Author:** Féliz Luberne
- **Co-authors:** Nicolas Gilhodes, Côme Bonneviale
- **Lesson:** L09

## Context

[costs.md](../costs.md#l09-labels) writes down our label convention. This records
why attribution works by labels at all, the question someone will ask when the
platform has four teams on it instead of one.

The facts that constrain it:

- **One project, many groups.** `data-engineering-i2` holds the whole class: our
  resources sit beside every other group's, on one billing account that the
  teacher holds. We cannot create a project, nor see the billing account
  ([costs.md, budget](../costs.md#l09-the-budget-alert)).
- **Our largest cost is not a resource but a job.** BigQuery analysis was 17.3 GiB
  billed over 30 days against 0.54 GiB stored ([costs.md](../costs.md#l09-our-largest-cost-and-its-shape)).
  Google bills a query to the job that ran it: a label on `toes_gold` does not
  reach the query that reads it. Our jobs carry only `dbt_invocation_id`, which
  says which run, not whose.
- **Nothing was labelled before 2026-11-07 15:15 UTC**, and labels do not apply
  backwards: the project's whole history is unattributable.
- **The free tiers belong to the billing account, not to us.** 1 TiB of queries,
  10 GiB of BigQuery storage and 0.5 GiB of images a month (pricing pages,
  2026-11-07) are shared by every group of the class: whether our usage costs
  money depends on the other groups' usage, which we cannot see.
- **What we can read:** `INFORMATION_SCHEMA.JOBS` for the whole project (who ran
  what, how many bytes, with which labels), and the labels on our resources. No
  billing export.

## Options considered

| Option | Buys you | Costs you |
|---|---|---|
| **Labels on every resource (ours)** | One project, one bill, attribution by a query on the billing export: `GROUP BY labels.team` | Labels apply forward only; nothing enforces them on what is made in the console; jobs need their own labels |
| **A project per team** | Attribution for free (the project *is* the line on the bill), and a hard boundary for access and quotas | A project to provision per team, which we cannot do; data shared across teams needs cross-project grants or views |
| **Tags instead of labels** | Inherited down the hierarchy, and can be required by organisation policy, so an untagged resource cannot be created | Organisation-level setup (tag keys, policies) that we do not have |
| **Split the bill by hand** | Nothing to set up | Somebody's afternoon every month, and it is always wrong: a shared query has no obvious owner |

## Criteria

- **Possible with our rights.** Only labels: we cannot create projects or
  organisation tags.
- **Applied without anyone remembering.** `default_labels` in the Terraform
  provider puts `team`, `environment` and `managed_by` on every resource the code
  declares, including the next one; only `layer` is written per resource.
- **Reaches the largest cost.** Resource labels cover storage, not queries; job
  labels are needed for analysis, and dbt can set them.
- **Readable by a query**, not by an afternoon.

## Decision

Spend is attributed by **labels on every resource, set through Terraform**
(`team`, `environment`, `layer`, `managed_by`; convention in
[costs.md](../costs.md#l09-labels)), and read by grouping on them: on the billing
export once we can see it, on `INFORMATION_SCHEMA.JOBS` and resource metadata
until then. The one resource outside Terraform, the state bucket, is labelled by
hand and says so (`managed_by=hand`).

## Consequences

- **Easier:** any resource added through Terraform is attributed from its first
  hour; one query answers "what does `layer=gold` cost".
- **Harder, and not solved yet:**
  - **Queries are not attributed.** Until dbt sets job labels (`team`,
    `environment`, `layer` on each job, through its query comment), analysis, our
    largest cost, is attributable only by who ran it (`user_email` in `JOBS`), not
    by label.
  - **Nothing enforces labels outside Terraform.** A bucket made in the console
    has none, and nothing refuses it. The CI only checks `fmt` and `validate`.
  - **Before 2026-11-07 15:15 UTC, everything is unattributed**, and stays so.
- **Watch:** the share of spend with no `team` label, once a billing export is
  visible. Above a few per cent, find the unlabelled resource or job first.

## With ten teams

The answer is not more labels. Ten teams in one project means ten teams who can
read, overwrite and delete each other's data (today, every editor of the project
can delete our bronze: [ADR-0008](0008-remote-state.md)), one quota they compete
for, and a bill that is only as right as the least careful team's labels.

What we would do instead:

1. **A project per team**, created from a Terraform module, so the project is the
   line on the bill and the access boundary at the same time.
2. **Shared data published, not shared projects**: a gold dataset exposed to the
   other teams through authorized views or dataset-level grants, so who reads
   whose data is a grant somebody approved.
3. **Tags enforced by policy** at the organisation level for what must never be
   missing (`team`, `environment`), so an untagged resource cannot be created
   rather than found a month later.
4. **Labels kept for what is inside a team**: `layer`, `managed_by`, and job labels
   on every query, where a project boundary cannot help.

**What would change our mind about labels today:** a second group writing into
our datasets, or a cost we cannot attribute that is larger than the ones we can.
Either means the boundary has to be a project, not a convention.
