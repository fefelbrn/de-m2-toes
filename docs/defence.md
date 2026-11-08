# Ready to defend

Step 11. Who defends which decision, the three answers for each, the
cross-questions we rehearse, the video's running order and the pitch's clock.
Session 12: 10-minute pitch, 5 minutes of questions; each member is asked about
one decision they did not choose.

## Who claims which decision

The rule: at least two each, and nobody claims one they wrote alone. Every ADR
has three authors or more (the `Author` and `Co-authors` lines of each), so no claim below is of a
decision its claimer wrote alone. *Each member confirms by a commit that adds
their name to the `Claimed by` line of their two ADRs.*

| ADR | Decision | Written by | Claimed by |
|---|---|---|---|
| [0001](adr/0001-target-architecture.md) | Two tiers: files in Cloud Storage, modelled layers in BigQuery | the five of us | Féliz |
| [0002](adr/0002-bronze-layout.md) | Bronze as zstd Parquet, all strings, by ingest date | Féliz, Ugo, Thomas | Thomas |
| [0003](adr/0003-ingestion-modes.md) | Id cursor for the database, Kafka consumer for the clickstream, at least once | Féliz, Nicolas, Ugo | Ugo |
| [0004](adr/0004-warehouse-pricing.md) | On-demand pricing, capped per query | Féliz, Côme, Nicolas | Nicolas |
| [0005](adr/0005-materialisations.md) | Views in staging, tables from the joins up, nothing incremental | Féliz, Côme, Thomas | Côme |
| [0006](adr/0006-image-tags.md) | Images tagged with the commit, the class registry, keep the running tag and the one before | Ugo, Féliz, Thomas | Féliz |
| [0007](adr/0007-idempotency.md) | Reruns replace, never append | Féliz, Ugo, Thomas | Thomas |
| [0008](adr/0008-remote-state.md) | Terraform state in our own versioned bucket | Féliz, Côme, Nicolas | Ugo |
| [0009](adr/0009-cost-attribution.md) | Spend attributed by labels set through Terraform | Féliz, Nicolas, Côme | Nicolas |
| [0010](adr/0010-data-classification.md) | Access by column class, policy tags, gold free of personal columns | Féliz, Thomas, Côme | Côme |

## The three answers, per decision

Each card: what we decided and instead of what; what it costs us; what would
change our mind. Learn the third line first: it is the one that separates a
defence from a description.

**0001 · Two tiers.** Bucket for raw files, BigQuery for silver and gold,
instead of everything in the warehouse (no untouched copy of what arrived) or a
lake of files only (no SQL engine for analysts, access control by hand).
*Costs:* two systems to keep in step, and the hand-off between them (external
tables) is where we hit our limits: policy tags cannot reach a plain external
table (10.2). *Changes our mind:* if bronze were only ever read by BigQuery, we
would land it as native or BigLake tables and drop the external hop.

**0002 · Bronze layout.** zstd Parquet, every column a string, partitioned by
the day it landed, instead of CSV (3.4× larger), typed Parquet (inference lost
phone numbers' leading zero) or partitioning by business date (only `orders` has
one). *Costs:* every column needs a cast in silver; a question by order date
reads a whole load. *Changes our mind:* loads so frequent they make many tiny
files (we measured 8,649 small objects), or reprocessing by business date across
many loads.

**0003 · Ingestion modes.** Incremental append on the integer id for the
database, a Kafka consumer committing after the write for the clickstream, both
at least once, instead of a daily full refresh (a copy per day) or change data
capture (a replication slot holding WAL while nobody reads). *Costs:* updates and
deletes in the source are invisible, and silver must deduplicate three bronze
shapes. *Changes our mind:* a model needing current stock or prices, or
deletions; the erasure of 10.3 is exactly that case: Airbyte will never see the
shop delete a customer.

**0004 · Pricing.** On-demand with a 1 GiB cap per query, instead of capacity
slots (paid whether we query or not) or a commitment (years, for a ten-week
project). *Costs:* the bill is unbounded in principle: a console query has no
cap. *Changes our mind:* above 40 TiB processed a month, a tenth of the
crossover, price slots seriously; any legitimate query above 1 GiB raises the cap
on purpose, with the ADR updated.

**0005 · Materialisations.** Views in staging, tables for `int_order_lines` and
gold, instead of views everywhere (every reader reruns the copy search, 700×
dearer) or incremental models (a rule for late rows). *Costs:* gold is as fresh
as the last build, and every build rebuilds everything. *Changes our mind:*
`int_order_lines` above 1 minute or 10 GB per build (157 MiB today): make it
incremental on `order_id`, and define what "new" means for an order whose copy
arrives later.

**0006 · Image tags.** Tag = the git commit (`15c0437` for dbt), digest recorded beside
it, instead of `latest`, a date or a semantic version; images in the class
registry `dataeng`, instead of Docker Hub or a registry of our own (denied).
Rollback: pull the previous tag, check its digest, revert the DAG line, clear the day. *Costs:* we can
push but not delete, so retention is a policy we cannot apply; the images are our
largest stored resource (0.91 GiB, ledger 9.3). *Changes our mind:* a registry
of our own, with a cleanup policy keeping the last N tags.

**0007 · Idempotency.** Every writing task replaces what it owns: one file per
shop day, a key dedup in staging, `CREATE OR REPLACE` above, instead of `MERGE`
into stored tables or appending and deduplicating later. *Costs:* every run
rebuilds all of silver and gold, so cost grows with history; reruns are safe in
sequence, not in parallel (the back-fill that collided on a seed). *Changes our
mind:* an interval wider than one day, or the `unique` test on the staging key
failing: the dedup would be hiding something.

**0008 · Remote state.** A versioned bucket of our own, instead of local state
(one laptop) or Terraform Cloud (an account each, and a key we cannot create).
*Costs:* a bucket Terraform cannot manage, and every editor of the class project
can read and delete it. *Changes our mind:* the state holding a secret (lock the
bucket to the five of us first), or applies moving to CI.

**0009 · Cost attribution.** Labels on every resource through `default_labels`,
instead of a project per team (we cannot create projects), tags (organisation
setup) or splitting the bill by hand. *Costs:* labels apply forward only, and our
largest cost, queries, carries none: a dataset's label does not reach the job.
*Changes our mind:* at ten teams, a project per team, not more labels.

**0010 · Data classification.** Grant by the class of a column, enforced by
policy tags, instead of a view per consumer, a dataset per level, or trust.
*Costs:* a tag can fail silently, and ours did: a project-level Fine-Grained
Reader made it refuse nobody in the class. *Changes our mind:* if tags keep
failing silently, a separate dataset for sensitive columns: coarse, but it holds.

## Cross-questions to rehearse

One member asks, another answers, on a decision they claimed but did not write.
Ten minutes each. Record who asked whom, and the gap it found, in the issue (#72).

| Asks | Answers | Question |
|---|---|---|
| Côme | Thomas | "Your pipeline reruns an interval. Convince me it does not duplicate." (0007) |
| Thomas | Ugo | "Somebody deletes your state file this afternoon. Walk me through the morning." (0008) |
| Ugo | Nicolas | "What is the most expensive thing on this platform, and how do you know?" (0009, ledger) |
| Nicolas | Côme | "An analyst needs the city but not the street. What happens?" (0010, governance.md) |
| Féliz | Thomas | "Why did you partition bronze on that, and what at a hundred times the volume?" (0002) |
| Thomas | Féliz | "Why is the image tag the commit and not `latest`? How do you roll back?" (0006) |

The short answers, so the questioner knows what a good one contains:

- **Rerun, no duplicate:** the extractor replaces the day's file, staging keeps
  one row per key, gold is rebuilt whole; proven by the back-fill of 7.3 (counts
  matched the prediction exactly). The exception: two builds at once.
- **State deleted:** restore the previous object version (`gcloud storage cp
  …default.tfstate#<generation>`), then `plan` must say *No changes*. If the bucket
  is gone too, re-import with the `import` blocks. Nobody applies before that: the
  plan would want to create everything.
- **Most expensive:** BigQuery analysis, from `INFORMATION_SCHEMA.JOBS`; a build
  billed 3× what it read because of the 10 MiB minimum, cut from 1,020 to 753 MiB.
  In storage, the Docker images.
- **City, not street:** both are `pii.contact` in bronze; no analyst reads bronze.
  The route is a request, and an engineer adds the city to a gold model as its own
  column, reviewed in a pull request; the street never leaves bronze.
- **Bronze partition at ×100:** by ingest date still; the cost that grows is
  repeated full copies (we measured it in L02), which incremental landing (0003)
  already avoids.

## The video (5–8 minutes, everyone speaks)

Recorded against the platform running, on one laptop, with the failures left in.
Link in [README.md](../README.md) (unlisted, not private).

| Time | Who | On screen | Command or place |
|---|---|---|---|
| 0:00–1:00 | Féliz | The diagram: what it does, for whom (analysts, the ML team) | [architecture.md](architecture.md) |
| 1:00–2:30 | Thomas | Trigger the DAG, narrate the tasks while they run | Airflow UI, `localhost:8088`, `toes_daily` → Trigger |
| 2:30–3:30 | Ugo | The data arriving: the new day's file in bronze, then the rows | `gcloud storage ls -l gs://data-engineering-i2-toes-futcn/bronze/extract_day/orders/`; the DAG green |
| 3:30–4:30 | Nicolas | The daily report: rows that were not there before the run | `SELECT order_date, SUM(units_sold), SUM(revenue) FROM toes_gold.fct_daily_demand GROUP BY 1 ORDER BY 1 DESC LIMIT 5` |
| 4:30–6:00 | Côme | One thing that protects it: the quality gate firing on the poison row, or `terraform plan` saying *No changes* | `orchestration/drills/poison_row.py add`, rerun, red; `remove` |
| 6:00–6:30 | Féliz | What we would do with another month | BigLake bronze, dbt job labels, a registry of our own |

**Before recording:** Airflow up, the images `toes-ingestion:f56c098` and
`toes-dbt:15c0437` on the laptop, `gcloud auth application-default login` fresh,
the extractor's shop day noted (run day − 39) so the new rows can be shown.

## The pitch (10 minutes, rehearsed once against a clock)

| Minutes | What | Who | Material |
|---|---|---|---|
| 1 | The problem, in business terms: analysts query the shop's database, revenue disagrees, cards and passwords sit in what they read, the ML team has no daily demand | Féliz | README, first paragraph |
| 2 | What we built, at the diagram's level | Thomas | architecture.md |
| 2 | Decision 1: reruns replace, never append (0007), with the back-fill that proved it and the one that collided | Ugo | ADR-0007, orchestration.md |
| 2 | Decision 2: access by class (0010), and the tag that refused nobody | Côme | ADR-0010, governance.md |
| 2 | What went wrong and what we did: the quality gate that was an alarm, not a lock; the erasure script that nearly erased another customer | Nicolas | orchestration.md, runbooks/erasure.md |
| 1 | What next | Féliz | |

Rehearsal: run it once with a phone timer, note the real time per section, cut
the longest. Groups that do not rehearse run to fourteen minutes.

### Things that went wrong, our strongest material

- **The quality gate was an alarm** (7.3): with `dbt run` then `dbt test`,
  +99,990 of revenue that did not exist reached gold before a test ran. Switched
  to `dbt build`, fired again: 29 nodes skipped, gold untouched.
- **The back-fill collided** (7.3): `backfill create` ignored the DAG's
  `max_active_runs=1` and started four builds; three failed on the same seed.
- **The erasure script nearly erased another customer** (10.3): the same four
  events were in bronze under two customers; following the session would have
  deleted the other person's.
- **Our tags refused nobody** (10.2): a project-level grant bypassed them; we
  found out only because we tested the refusal.
- **Airbyte landed card expiry dates** that our data dictionary said were never
  ingested (found in 10.3).
- **Our cost prediction was wrong** (9.2): 640 MiB predicted, 753 measured;
  testing a view rereads bronze.
