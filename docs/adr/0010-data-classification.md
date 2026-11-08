# ADR-0010: Access is decided by the class of a column, enforced with policy tags, and gold is kept free of personal columns

- **Status:** accepted
- **Date:** 2026-11-07
- **Author:** Féliz Luberne
- **Co-authors:** Thomas Alaph, Côme Bonneviale
- **Lesson:** L10

## Context

[governance.md](../governance.md) gives every column of our four datasets a
class (`public`, `internal`, `pii.pseudonym`, `pii.contact`, `unclassified`) and
says which role may read which class. This records why access is granted by
classification at all, rather than by one of the simpler things we could have
done.

The facts that constrain it, all measured on 2026-11-07:

- **Personal columns are few and spread out.** `buyer_id` is in 9 tables across
  bronze, silver and the warehouse; free text (`r_desc`, `title`, `p_desc`) in 6;
  phone and address in one external table, and names, e-mails and card expiry in
  files no table reads. Gold holds none: the fact is aggregated by day, product
  and country.
- **New tables keep arriving.** Eight staging views, five dbt tables, seven
  warehouse tables in five weeks; each new model that carries `buyer_id` is a new
  place to protect.
- **Three kinds of reader.** Analysts and the ML job need gold; engineers need
  everything, because they build and debug it.
- **What we can enforce is limited, and we found out by trying** (step 10.2): a
  policy tag on a native table works; on our plain external tables BigQuery
  refuses the tag; and Fine-Grained Reader is granted to us at project level, so
  our own tags refused nothing to anyone in the class.

## Options considered

| Option | Buys you | Costs you | Here |
|---|---|---|---|
| **Classify columns, grant on the class (ours)** | One rule survives new tables: tag the column once, and every query from every role is checked against the class. Auditable: the policy is a file and a taxonomy, and "who can read `pii.contact`" is one IAM policy | Two grants to reason about (the dataset role and the tag); and a tag that silently protects nothing if misconfigured | We met the second cost for real: our tags were bypassed by a project-level grant, and the bronze column that most needed one could not take it |
| **A view per consumer** | Exactly the right shape for each reader, no tagging, works on external tables | A view to maintain per consumer, forever; every new column is a decision in N views; a forgotten view leaks | Our gold layer is, in effect, the analysts' and ML's view, and it already holds no personal column. One consumer surface we can keep; one per consumer we could not |
| **A dataset per sensitivity level** | Simple, coarse, hard to get wrong: grant a dataset, done | The same data copied twice, two things to keep in step; a column changes class and moves dataset | Half-true already: silver holds the pseudonyms, gold does not. Splitting silver again by class would copy every staging model |
| **Trust people not to query it** | Nothing to build | It is not a control; the audit log will eventually prove it | What we had until step 10: every editor of the class project can read every column of ours, and our `JOBS` audit cannot even say which columns were read |

## Criteria

- **Survives the next table.** Classification does (tag the column in the model's
  YAML or schema); views and split datasets need a new decision per consumer or
  per copy.
- **Fails loudly, not silently.** A tag that is bypassed fails silently, which is
  its main weakness; we found ours only because we tested the refusal. A view
  that leaks also fails silently. A split dataset fails least: there is nothing to
  bypass inside a dataset you cannot open.
- **Works where our data is.** Tags need native or BigLake tables; our most
  sensitive data is in plain external tables and files. Views and datasets work
  over anything.
- **Cost to keep in step.** Lowest for classification (one policy, one
  taxonomy), highest for a view per consumer.

## Decision

Access is decided **by the class of each column**, written in
[governance.md](../governance.md) and enforced with **policy tags** of the
taxonomy `toes-data-classes` ([governance.tf](../../infra/terraform/governance.tf)),
engineers holding Fine-Grained Reader on every tag and nobody else.

And, because a tag can fail silently and cannot reach our external tables, a
second line that does not depend on tags: **gold, the only layer analysts and the
ML job read, holds no personal column**, which every dbt model review checks.
Classification decides who may read a column; the layering keeps the columns
that need deciding away from the readers who should not have them.

## Consequences

- **Easier:** a new model with `buyer_id` is protected by tagging one column, not
  by a new view; "show me your classification and who can read each class" is
  answered by one file and one IAM policy per tag.
- **Harder:**
  - **Tags must be tested by refusal, every time something changes.** Our first
    test passed for the wrong reason: the column was readable because of a
    project-level grant, not because of our grant. A check that only confirms
    engineers can read proves nothing.
  - **dbt recreates tables on every build**, so tags on dbt models must be set in
    dbt (`policy_tags` with `persist_docs`), or a build erases them.
  - **Our sensitive bronze is out of reach** until the external tables become
    BigLake tables (a connection and a service account we cannot create), and the
    files themselves are protected only by bucket access.
- **What is enforced today, honestly:** two columns tagged, refused to nobody in
  the class because of the project-level grant; the gaps are listed in
  [governance.md](../governance.md#gaps-between-the-matrix-and-reality).
- **What would change our mind:**
  - **Tags keep failing silently** (bypassed again, or lost on a rebuild): move
    the sensitive columns into a separate dataset nobody but engineers can open,
    accepting the copy, because a coarse control that holds beats a fine one that
    does not.
  - **Two or three consumers with different shapes** (a finance team needing
    revenue per customer, say): a view per consumer for those, on top of the
    classes, not instead of them.
  - **The bronze files stay the largest risk**: then the next control is not a tag
    at all but the bucket's IAM, removing the project-wide roles, which needs a
    project administrator.
