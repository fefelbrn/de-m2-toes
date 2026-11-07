# Governance

Who may read what in our warehouse, and why. Every column of the four datasets
(`toes_bronze`, `toes_silver`, `toes_gold`, `toes_warehouse`) has a class and an
owner below; the access matrix says what each role may do with each class.
Columns read from `INFORMATION_SCHEMA.COLUMNS` on 2026-11-07: 32 tables and
views, every column listed (`fct_order_items` added on 2026-11-07).

## Classes

| Class | What it holds | Comes from the data dictionary's |
|---|---|---|
| `public` | What the shop already shows anyone: the catalogue, the calendar | No |
| `internal` | Business data with no personal content: orders, quantities, prices paid, technical columns | No |
| `pii.pseudonym` | An identifier that points to one person through another table (`buyer_id`, `c_id`, `session_id`, `address_id`) | Pseudonymous |
| `pii.contact` | Directly identifies or locates a person: phone, street, city, postcode, region | Yes |
| `unclassified` | Free text somebody typed; it may contain anything, including a name or a phone number. We cannot tell, so we do not pretend to | Possible |

Passwords and card numbers are not in the warehouse: the step 2 export left
those tables out ([data-dictionary.md](data-dictionary.md#not-landed-tables-holding-secrets)),
and Airbyte skips `customer.pwd`. **But the bucket holds more than the tables
below show**: see [Files no table reads](#files-no-table-reads).

**Owner.** For every column today: **the group** (the five of us, team `toes`),
the people who built the table and can answer for it. The engineer who changes a
model answers for its columns' classes in the same pull request. The row
`owner` in each table below is that, unless it says otherwise.

## Columns that appear in many tables

Classified once here; the tables below name them without repeating the row.

| Column | Class | Why |
|---|---|---|
| `_airbyte_raw_id`, `_airbyte_extracted_at`, `_airbyte_meta`, `_airbyte_generation_id` | internal | Airbyte's bookkeeping: a row id, a timestamp, a JSON of load errors, a sync number. No personal content |
| `ingest_date`, `extracted_at`, `_extracted_at`, `emitted_date` | internal | When a row was landed or read |
| `order_id`, `order_line_id` | internal | Identify an order, not a person; they reach a person only through `buyer_id`, which is classified on its own |
| `p_id`, `category_id`, `category_name` | public | The shop's catalogue |
| `buyer_id` | **pii.pseudonym** | The customer: leads to a name, a phone and an address through the `customer` table of the source |

## Bronze: `toes_bronze` (external tables over the bucket)

| Table | Column | Class | Why |
|---|---|---|---|
| `shipping_details` | `phone` | **pii.contact** | Directly identifies a person |
| | `street_address`, `city`, `zip`, `state` | **pii.contact** | Together they locate a person's home |
| | `country` | **pii.contact** | Part of the address here (six values on its own; see silver) |
| | `address_id` | **pii.pseudonym** | Points to one customer through `customer_shipping` |
| `customer_shipping` | `c_id` | **pii.pseudonym** | The customer |
| | `address_id` | **pii.pseudonym** | As above |
| | `is_default` | internal | A flag |
| `review` | `r_desc` | **unclassified** | Free text a customer wrote: may contain anything |
| | `title` | **unclassified** | Free text a customer wrote |
| | `buyer_id` | **pii.pseudonym** | The author |
| | `review_id`, `rating`, `seller_product_flag` | internal | No personal content |
| `product` | `p_desc` | **unclassified** | Free text written by sellers; a seller can be a person and the text is not checked |
| | `p_name`, `price` | public | Shown in the shop |
| | `qty` | internal | Stock level |
| `product_reviews` | `review_id` | internal | Links a review to a product |
| `orders` | `buyer_id` | **pii.pseudonym** | |
| | `order_date`, `payment_id`, `discount_id` | internal | No personal content |
| `order_items` | `qty`, `price_at_purchase` | internal | |
| `extract_day_orders` | `buyer_id` | **pii.pseudonym** | Same columns as `orders`, written by our extractor |
| | `order_date`, `payment_id`, `discount_id` | internal | |
| `extract_day_order_items` | `qty`, `price_at_purchase`, `order_date` | internal | |
| `clickstream` | `session_id` | **pii.pseudonym** | Ties one visit's path to one person |
| | `buyer_id` | **pii.pseudonym** | |
| | `event_id`, `event_type`, `schema_version`, `event_time`, `emitted_at`, `qty`, `price`, `payment_method`, `amount`, `currency`, `items`, `kafka_partition`, `kafka_offset` | internal | What happened and when; `items` is structured JSON of product lines, not free text |

### Files no table reads

The external tables expose ten datasets of bronze. The bucket holds more, found
while writing the erasure runbook on 2026-11-07, and nothing classified them
until then. Classed here, at file level, since no column-level control reaches
a file:

| Files | Columns | Class |
|---|---|---|
| `bronze/postgres/customer/` (Airbyte) | `email`, `fname`, `lname`, `phone` | **pii.contact** |
| | `c_id` | pii.pseudonym |
| `bronze/postgres/payment_details/` (Airbyte) | `billing_address` | **pii.contact** |
| | `expiry_date` | **pii.contact**: card data, landed by Airbyte in step 3.1; the data dictionary said "not landed" until 2026-11-07 and now says which columns are in bronze |
| `bronze/postgres/{customer_shipping,shipping_details,orders,order_items,review,product_reviews,product}/` | as their tables above | as above |
| `bronze/{buyer,cart,wishlist_item,returns,subscription,customer_payment}/` (step 2 export) | `buyer_id`, `c_id` | pii.pseudonym; the other columns internal |
| `bronze/{payment,shipment,cart_items,review_images,seller_reviews}/` | keys to orders, reviews, carts; `review_img` (a URL) | internal |
| `bronze/seller/` | `seller_name` | pii.contact when filled (a seller can be a person); empty on every row today |
| `bronze/_dlq/clickstream/*.jsonl` | `raw`, the rejected message as received | **unclassified**: may hold a `buyer_id` or anything else |

Anyone who can read the bucket reads all of it: today every editor of the class
project ([infra/iam.md](../infra/iam.md)).

## Silver: `toes_silver` (dbt staging views and intermediate tables)

Staging dropped the contact columns: `stg_shipping_details` keeps only
`address_id` and `country` ([transform/README.md](../transform/README.md)).

| Table | Column | Class | Why |
|---|---|---|---|
| `stg_shipping_details` | `address_id` | **pii.pseudonym** | |
| | `country` | internal | Six values, separated from the address: does not locate a person |
| `stg_customer_shipping` | `c_id`, `address_id` | **pii.pseudonym** | |
| | `is_default` | internal | |
| `stg_review` | `review_text`, `title` | **unclassified** | Free text, carried from bronze unchanged |
| | `buyer_id` | **pii.pseudonym** | |
| | `review_id`, `rating` | internal | |
| `stg_product` | `p_desc` | **unclassified** | Free text by sellers |
| | `p_name`, `price` | public | |
| | `stock` | internal | |
| `stg_product_reviews` | `review_id` | internal | |
| `stg_orders` | `buyer_id` | **pii.pseudonym** | |
| | `payment_id`, `order_date` | internal | |
| `stg_order_items` | `qty`, `price_at_purchase` | internal | |
| `stg_clickstream` | `session_id`, `buyer_id` | **pii.pseudonym** | |
| | `event_id`, `event_type`, `schema_version`, `event_at`, `emitted_at`, `qty`, `price`, `payment_method`, `amount`, `currency`, `items`, `kafka_partition`, `kafka_offset` | internal | |
| `int_order_lines` | `buyer_id` | **pii.pseudonym** | Kept on each line for the join to country |
| | `order_date`, `country`, `qty`, `price_at_purchase`, `line_revenue` | internal | |
| `categories` (seed) | `category_desc` | public | Two fixed descriptions from the source |

## Gold: `toes_gold` (what analysts and the ML team read)

No personal column reaches gold: `fct_daily_demand` is aggregated by day,
product and country, `fct_order_items` keeps one row per order line without the
buyer, and `buyer_id` stops in `int_order_lines`.

| Table | Column | Class | Why |
|---|---|---|---|
| `fct_daily_demand` | `order_date`, `country`, `units_sold`, `revenue`, `order_lines` | internal | Aggregates; the smallest cell is one product, one country, one day |
| `fct_order_items` | `order_date`, `country`, `qty`, `price_at_purchase`, `line_revenue` | internal | One row per order line, without `buyer_id`: an order reaches a person only through silver (added 2026-11-07) |
| `dim_product` | `p_name`, `list_price` | public | |
| `dim_country` | `country` | internal | |
| `dim_date` | `date_day`, `year`, `quarter`, `month`, `month_name`, `iso_week`, `day_name`, `is_weekend` | public | A calendar |

A gold cell can still be one order (one product, one country, one day, one
line): aggregation lowers the risk, it does not remove it. We class it
internal, not public, for that reason.

## Warehouse: `toes_warehouse` (step 4's tuned copies)

| Table | Column | Class | Why |
|---|---|---|---|
| `review` | `r_desc`, `title` | **unclassified** | Copied from bronze |
| | `buyer_id` | **pii.pseudonym** | |
| | `review_id`, `rating`, `seller_product_flag` | internal | |
| `product_c` | `p_desc` | **unclassified** | |
| | `p_name`, `price` | public | |
| | `qty` | internal | |
| `orders_p` | `buyer_id` | **pii.pseudonym** | |
| | `order_date`, `payment_id`, `discount_id` | internal | |
| `order_items_p` | `qty`, `price_at_purchase`, `order_date` | internal | |
| `product_reviews_c` | `review_id` | internal | |
| `mv_daily_demand` | `order_date`, `units`, `order_lines` | internal | |
| `mv_monthly_demand` | `order_month`, `units`, `order_lines` | internal | |

## Where the sensitive columns are

| Class | Tables |
|---|---|
| **pii.contact** | `toes_bronze.shipping_details`; and, with no table over them, the files of `bronze/postgres/customer/` and `bronze/postgres/payment_details/` |
| **unclassified** | `review.r_desc`, `review.title`, `product.p_desc`, in bronze, silver (`stg_review`, `stg_product`) and the warehouse (`review`, `product_c`) |
| **pii.pseudonym** | `buyer_id` in 9 tables, `c_id`, `address_id`, `session_id` in bronze and silver; none in gold |

## Access matrix

Three roles. `read` means select the column; nobody but the pipeline writes.

| Role | Who, today | public | internal | pii.pseudonym | pii.contact | unclassified |
|---|---|---|---|---|---|---|
| **Analyst** | the shop's analysts (none has an account yet) | read | read | no | no | no |
| **ML service account** | the ML team's job reading `fct_daily_demand` (does not exist yet: we cannot create service accounts) | read | read | no | no | no |
| **Engineer** | the five of us | read | read | read | read | read |

The pipeline runs under the engineers' own accounts (no service account can be
created), so it has the engineer's column.

### When the answer is no

A rule with no way round it is a rule people route around. For each `no`:

| Role × class | What they do when they genuinely need it |
|---|---|
| Analyst × `pii.pseudonym` | Ask for an aggregate: an engineer adds the measure to gold (count of distinct buyers per day, for example) so the id never leaves silver. Open an issue labelled `data-request` saying what question it answers |
| Analyst × `pii.contact` | No standing access. A one-off extract for a stated purpose (a delivery complaint, a legal request), approved by two engineers in the issue, run by an engineer, and the issue records what was handed over and when it was deleted |
| Analyst × `unclassified` | Ask for the reviews with the text redacted or classified first: an engineer can produce `rating` and length per review without the text. If the text itself is needed (sentiment work), the same two-engineer approval as `pii.contact`, because we do not know what it holds |
| ML service account × `pii.pseudonym`, `pii.contact`, `unclassified` | The ML job reads gold only. A feature that needs a person-level column becomes a gold model, reviewed in a pull request like any other, so the decision to expose it is written down |
| Engineer | No `no`. Engineers read everything because they build and debug it; that is the risk the audit log is for (step 10.2) |

What the matrix promises and what we could enforce on 2026-11-07 are not the
same thing: every editor of the class project can read every column here,
through the project-wide roles. What we enforced, what was refused and what was
not, and every gap, are below.

## What reads the sensitive tables (audit, before enforcing)

Tagging a column takes effect at once, for every reader, so we looked first.
The Data Access audit logs are closed to us (`logging.privateLogEntries.list`
is not granted), so the audit is `INFORMATION_SCHEMA.JOBS` for the whole
project: who read which table, not which column. Read on 2026-11-07, 180 days:

| Table | Reads | Last | By |
|---|---|---|---|
| `toes_bronze.shipping_details` | 137 | 2026-11-07 15:47 | dbt, under one member's account |
| `toes_bronze.review` | 98 | 2026-11-07 15:47 | dbt |
| `toes_bronze.customer_shipping` | 155 | 2026-11-07 15:47 | dbt |
| `toes_warehouse.review` | 2 | 2026-10-30 | step 4's benchmark |
| `toes_warehouse.orders_p` | 0 | never | |

So we tagged two columns of `toes_warehouse`, which nothing in the pipeline
reads, rather than the bronze columns dbt reads every run.

## What is enforced

All in [`infra/terraform/governance.tf`](../infra/terraform/governance.tf) and
[`iam.tf`](../infra/terraform/iam.tf), applied on 2026-11-07.

- **A taxonomy, `toes-data-classes`** (europe-west1, fine-grained access control
  on), with one policy tag per sensitive class: `pii-contact`, `pii-pseudonym`,
  `unclassified` (dots are not allowed in tag names). `public` and `internal`
  need no tag.
- **Two columns tagged**, with `bq update` of the table schema (the tables are
  not Terraform resources): `toes_warehouse.review.r_desc` → `unclassified`,
  `toes_warehouse.orders_p.buyer_id` → `pii-pseudonym`.
- **The matrix in code:** the five engineers hold
  `roles/datacatalog.categoryFineGrainedReader` on the three tags (15 grants).
  Analysts and the ML account get none.
- **One grant narrowed:** our five named grants on `toes_warehouse` went from
  `dataEditor` to `dataViewer` (5 destroyed, 5 added). Step 4 is over and
  nothing in the pipeline writes the dataset; writing it again takes a pull
  request.
- **Labels of step 9 kept:** the plan touched no bucket or dataset; `toes_warehouse`
  still carries `team=toes`, `environment=prod`, `layer=warehouse`,
  `managed_by=terraform`. The taxonomy and its tags accept no labels.

## Was it refused? Not for us, and here is why

| Test, 2026-11-07 | Expected | Got |
|---|---|---|
| `SELECT COUNT(r_desc) FROM toes_warehouse.review`, before tagging | 111,323 | 111,323 |
| Same, after tagging, no grant on the tag yet, `--nouse_cache` | **Access Denied** | **111,323: not refused** |
| `SELECT COUNT(DISTINCT buyer_id) FROM toes_warehouse.orders_p`, after tagging | **Access Denied** | **100,014: not refused** |
| `SELECT COUNT(*), AVG(rating)` on `review` (no tagged column) | allowed | allowed |
| Tag `toes_bronze.shipping_details.phone` as `pii-contact` | tag set | **Refused by BigQuery:** `Policy tags are not supported on plain external tables. Use a BigLake table instead.` |

**Why the tagged columns were not refused:** the tag's own IAM policy was empty,
yet our account holds `datacatalog.categories.fineGrainedGet` **on the whole
project** (checked with `testIamPermissions`). Someone granted Fine-Grained Reader
at project level, most likely to every student. A project-level grant reads every
tagged column of every taxonomy in the project, other groups' as well as ours.
The tag is right; a grant above it makes it protect nothing against the class.
This is the failure ADR-0010 names: a tag that silently protects nothing.

**To see a refusal**, the query has to come from an account without that role.
We are asking a member whose account may differ, and the teacher, to run
`SELECT COUNT(r_desc) FROM toes_warehouse.review`; the result goes here.

## Gaps between the matrix and reality

| The matrix says | What we could enforce | Why not |
|---|---|---|
| Analysts and the ML account cannot read `pii.pseudonym` and `unclassified` | Tags exist and would refuse them, but nobody in the project is refused today | Fine-Grained Reader is granted at project level; removing it needs `resourcemanager.projects.setIamPolicy`, which we do not have. No analyst or ML account exists to test with, and we cannot create service accounts |
| Nobody but engineers reads `pii.contact` (`shipping_details.phone`, address columns) | Nothing | The bronze tables are plain external tables; policy tags need BigLake tables, which need a BigQuery connection and its service account, which we cannot create. The files in the bucket are readable by every project editor anyway |
| `unclassified` and `pii.pseudonym` are protected wherever they appear | Two columns in `toes_warehouse` only | The others are in bronze (external) or in silver views (a view's columns take the policy of the table underneath, which is external). `int_order_lines.buyer_id` is the next one: dbt recreates the table on every build, so the tag must be set in dbt (`policy_tags` on the column, with `persist_docs`), not with `bq update` |
| Engineers write silver and gold; nobody writes the warehouse | Our named grants say so | Every editor of the project (the class) keeps `WRITER` on every dataset through `projectWriters`, and Féliz's account stays `OWNER` of each dataset from creating it; neither is ours to remove |
| Audit: who read which column | Who read which table, from `INFORMATION_SCHEMA.JOBS` | Data Access audit logs need `logging.privateLogEntries.list` |

What would close most of them is one change we cannot make ourselves: the
project-wide roles (Editor, Fine-Grained Reader) replaced by the named grants
in our Terraform. Everything we declared is ready for that day.
