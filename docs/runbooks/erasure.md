# Runbook: erase one customer

Issue 10.3 (#70). A customer asked for their data to be erased, and the request
has been accepted (by whoever handles such requests for the shop; not us). Written
for the engineer who did not build the platform. Do the sections in order, and
record each time in the request's issue.

Tested once, on 2026-11-07, on a real customer of bronze (written below as
**`<id>`**; its SHA-256 starts `0e43cc81b09295a0`). The identifier is not written in
the repository: an erasure log that names the person defeats the erasure.

| Step | What | Time on 2026-11-07 |
|---|---|---|
| 1 | Find every row | 18 s (script), plus the BigQuery count |
| 2 | Bronze: rewrite the files | 26 s, 22 files, 32 rows |
| 3 | `toes_warehouse`: delete | 10 s, 4 tables, 6 rows |
| 4 | Silver and gold: `dbt build` | 23 s |
| 5 | Prove it | 17 s (script) + one query |
| | **Start to proof** | **5 min 16 s** (16:39:07 to 16:44:23 UTC) |
| 6 | The copies that survive | **not solved**: 7 days in the bucket, 7 days of BigQuery time travel plus Google's fail-safe, and the shop's own database |

Every command runs from the repository root, with your own Google login
(`gcloud auth application-default login`) and the venv one folder up
(`../.venv/bin/python3`).

## 1 · Find the person

A customer is `c_id` in the shop's customer tables and `buyer_id` everywhere
else: same value, a 28-character string such as `AE…`. From their rows the
person reaches further rows through keys: their addresses (`address_id` →
`shipping_details`, with phone and street), payment methods (`payment_id` →
`payment_details`, with billing address and card expiry), orders (`order_id` →
lines, payments, shipments, returns), reviews (`review_id` → product and seller
links, images) and carts (`cart_id` → cart lines).

**Where they can be**, as of 2026-11-07:

| Place | Tables or paths | Columns holding the person |
|---|---|---|
| Bucket, step 2 export | `bronze/{buyer,customer_payment,customer_shipping,shipping_details,orders,order_items,payment,shipment,returns,review,product_reviews,seller_reviews,review_images,subscription,cart,cart_items,wishlist_item}/` | `buyer_id`, `c_id`, then the linked keys |
| Bucket, Airbyte | `bronze/postgres/{customer,customer_shipping,shipping_details,payment_details,orders,order_items,review,product_reviews}/` | same; **`customer` holds name, e-mail and phone; `payment_details` the billing address** |
| Bucket, our extractors | `bronze/extract/orders/`, `bronze/extract_day/{orders,order_items}/` | `buyer_id`, `order_id` |
| Bucket, clickstream | `bronze/clickstream/`, and rejected events in `bronze/_dlq/clickstream/*.jsonl` | `buyer_id` |
| BigQuery, external | `toes_bronze.*` | read the bucket: nothing to do once the bucket is clean |
| BigQuery, views | `toes_silver.stg_*` | read bronze: nothing to do |
| BigQuery, tables | `toes_silver.int_order_lines` (`buyer_id`), `toes_gold.*` (aggregates, no `buyer_id`) | rebuilt by dbt |
| BigQuery, step 4 copies | `toes_warehouse.orders_p`, `review` (`buyer_id`), `order_items_p` (`order_id`), `product_reviews_c` (`review_id`) | not rebuilt by anything: delete by hand |

The script reads every file under `bronze/` and prints what it found; it changes
nothing:

```bash
../.venv/bin/python3 scripts/erasure.py find <id>
```

On 2026-11-07: `22 files, 32 rows`, linked keys `order_id` 867 and 112189,
`payment_id` 99511, `address_id` 187456, `review_id` 96867. Note the linked keys
in the issue: step 3 needs them.

And what BigQuery holds before (the photo to compare with in step 5):

```bash
bq query --nouse_legacy_sql --format=pretty "
SELECT 'silver.stg_orders' AS where_found, COUNT(*) AS rows_found FROM \`data-engineering-i2.toes_silver.stg_orders\` WHERE buyer_id = '<id>'
UNION ALL SELECT 'silver.stg_review', COUNT(*) FROM \`data-engineering-i2.toes_silver.stg_review\` WHERE buyer_id = '<id>'
UNION ALL SELECT 'silver.stg_customer_shipping', COUNT(*) FROM \`data-engineering-i2.toes_silver.stg_customer_shipping\` WHERE c_id = '<id>'
UNION ALL SELECT 'silver.stg_clickstream', COUNT(*) FROM \`data-engineering-i2.toes_silver.stg_clickstream\` WHERE buyer_id = '<id>'
UNION ALL SELECT 'silver.int_order_lines', COUNT(*) FROM \`data-engineering-i2.toes_silver.int_order_lines\` WHERE buyer_id = '<id>'
UNION ALL SELECT 'warehouse.orders_p', COUNT(*) FROM \`data-engineering-i2.toes_warehouse.orders_p\` WHERE buyer_id = '<id>'
UNION ALL SELECT 'warehouse.review', COUNT(*) FROM \`data-engineering-i2.toes_warehouse.review\` WHERE buyer_id = '<id>'"
```

On 2026-11-07: `stg_orders` 2, `stg_review` 1, `stg_customer_shipping` 1,
`stg_clickstream` 0, `int_order_lines` 1, `orders_p` 2, `review` 1.
Two of these surprised us, and both matter:

- **`int_order_lines` 1, not 2**: one of the two orders (112189) is the source's
  copy of the other (867); silver drops copies since step 5.2.
- **`stg_clickstream` 0, though bronze holds 4 of their events**: the same four
  events (same `event_id`, same session) are in bronze twice, once under this
  customer and once under **another** customer, and staging keeps the other
  copy. A first version of the script followed `session_id` too, and would have
  erased the other person's four events. It no longer follows sessions; **an
  erasure follows the person's own identifier and the keys of their own rows,
  never a key two people share.**

## 2 · Bronze

Bronze is append-only by design ([ADR-0002](../adr/0002-bronze-layout.md)); an
erasure is the one case where we rewrite it. The script reads each file found in
step 1 and uploads it again, under the same name, without the person's rows:

```bash
../.venv/bin/python3 scripts/erasure.py erase <id>
```

It prints one line per file, `rewrote gs://…: 222644 -> 222642 rows`. On
2026-11-07: **22 files rewritten in 26 seconds**, each short of exactly the rows
found in step 1. Done by hand (download, filter in pandas, upload) it would be
the same steps for 22 files across 4 writers' layouts: about an hour, and easy
to get one wrong.

**Do it before the next scheduled run** (`toes_daily`, [orchestration.md](../orchestration.md)):
a run that starts while files are being rewritten reads a mix.

## 3 · `toes_warehouse`

The step 4 copies are native tables nothing rebuilds. Delete the person's rows
and the rows reached through their keys from step 1:

```bash
bq query --nouse_legacy_sql "
DELETE FROM \`data-engineering-i2.toes_warehouse.orders_p\` WHERE buyer_id = '<id>';
DELETE FROM \`data-engineering-i2.toes_warehouse.order_items_p\` WHERE order_id IN (<order ids>);
DELETE FROM \`data-engineering-i2.toes_warehouse.review\` WHERE buyer_id = '<id>';
DELETE FROM \`data-engineering-i2.toes_warehouse.product_reviews_c\` WHERE review_id IN (<review ids>);"
```

On 2026-11-07: 2, 2, 1 and 1 rows, in 10 seconds. These deletes went through
although our named grants on `toes_warehouse` are read-only since step 10.2: the
project's `projectWriters` and the creator's `OWNER` still allow writing
([governance.md](../governance.md#gaps-between-the-matrix-and-reality)). The
column `orders_p.buyer_id` is policy-tagged: the engineer running this needs
Fine-Grained Reader on `pii-pseudonym`, which the five of us hold.

## 4 · Silver and gold

The views of silver read bronze at query time, so they forget the person as soon
as step 2 ends. The tables do not: `int_order_lines` and the four gold models
were built before. One build replaces them all (`CREATE OR REPLACE`):

```bash
cd transform
../../.venv/bin/python3 -m dbt.cli.main build --profiles-dir .
cd ..
```

It rebuilds the 8 staging views, `int_order_lines`, `dim_product`,
`dim_country`, `dim_date`, `fct_daily_demand`, reloads the `categories` seed, and
runs every test. On 2026-11-07: `PASS=46 WARN=1` (the usual `ac7` warning) in 23
seconds: the rewritten files kept their types.

Gold never held `buyer_id`, but its numbers did include the person's orders: one
order line fewer on that product, country and day after the build.

## 5 · Prove it

```bash
../.venv/bin/python3 scripts/erasure.py find <id>
```

and the BigQuery query of step 1 again, with `--nouse_cache`. On 2026-11-07, at
16:44:23 UTC: **`0 files, 0 rows`**, and **0 in every row** of the query.

Paste both outputs in the request's issue, with the start and end times, the
number of files and rows, and the person who ran it. That issue is the record;
the identifier stays in it, not in git.

What this proves: nothing **we can query today** holds the person. What it does
not: section 6.

## 6 · The copies that survive

Measured on 2026-11-07, right after step 5:

| Copy | Retention | Seen on 2026-11-07 | What we would have to do |
|---|---|---|---|
| **Bucket soft delete** | 7 days after each rewrite (`soft_delete_policy`, 604,800 s, the default) | `gcloud storage ls --soft-deleted` on `postgres/customer/…/` lists the old `2.parquet`, 12.64 MiB, with the person's name, e-mail and phone; restorable by anyone with rights on the bucket until 2026-11-14 | Shorten or disable soft delete on the bucket, through Terraform (`soft_delete_policy` on `google_storage_bucket.bronze`). Not decided: soft delete is also what saves bronze from a mistaken delete, and we have not chosen which risk to take. Whether a shorter policy also shortens copies already soft-deleted, we have not checked |
| **BigQuery time travel** | 7 days (`max_time_travel_hours` = 168, every dataset) | `SELECT … FOR SYSTEM_TIME AS OF '16:39'` found the person's **2 rows in `orders_p` and 1 in `int_order_lines`**, although dbt had replaced that table rather than deleted from it | Lower `max_time_travel_hours` to 48, the minimum, in `main.tf`: from 7 days to 2. Not done: it also shortens how far back we can undo our own mistakes |
| **BigQuery fail-safe** | 7 days after time travel, kept by Google, not readable by us | cannot be seen | Nothing we can do; it is part of the answer we give: up to 14 days in BigQuery, 2 + 7 at best |
| **The shop's database** | the source's | not ours to query or change | The erasure has to start there. Until it does, the person is in PostgreSQL, and a full re-sync of Airbyte (a stream reset) would land them in bronze again. Incremental syncs read only ids at or above the last cursor, so they would not; a reset would |
| **Laptops** | | the repository ignores `data/`, `legacy_csv/` and `*.parquet`; no local copy found on the machine that ran the test | Each member checks their own `data/` folder, and anyone who exported query results |

**The honest answer to "is it erased?"**: from everything we query, yes, in five
minutes. From the platform as a whole, not before 2026-11-14 in the bucket and
2026-11-21 in BigQuery, and not at all while the shop's database keeps the
customer.

## Who to tell

The person who accepted the request, with the issue's link: what was erased,
when, and the dates in section 6 after which the copies are gone too.
