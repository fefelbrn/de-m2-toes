# Governance

Who may read what in our warehouse, and why. Every column of the four datasets
(`toes_bronze`, `toes_silver`, `toes_gold`, `toes_warehouse`) has a class and an
owner below; the access matrix says what each role may do with each class.
Columns read from `INFORMATION_SCHEMA.COLUMNS` on 2026-11-07: 31 tables and
views, every column listed.

## Classes

| Class | What it holds | Comes from the data dictionary's |
|---|---|---|
| `public` | What the shop already shows anyone: the catalogue, the calendar | No |
| `internal` | Business data with no personal content: orders, quantities, prices paid, technical columns | No |
| `pii.pseudonym` | An identifier that points to one person through another table (`buyer_id`, `c_id`, `session_id`, `address_id`) | Pseudonymous |
| `pii.contact` | Directly identifies or locates a person: phone, street, city, postcode, region | Yes |
| `unclassified` | Free text somebody typed; it may contain anything, including a name or a phone number. We cannot tell, so we do not pretend to | Possible |

Secrets (passwords, card numbers) are not in this table because they are not in
the warehouse: the tables holding them were never ingested
([data-dictionary.md](data-dictionary.md#not-landed-tables-holding-secrets)).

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

The same columns exist as files in `gs://data-engineering-i2-toes-futcn/bronze/`,
which is what the external tables read; the bucket's access is the tables'
access ([infra/iam.md](../infra/iam.md)).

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

No personal column reaches gold: the fact is aggregated by day, product and
country, and `buyer_id` stops in `int_order_lines`.

| Table | Column | Class | Why |
|---|---|---|---|
| `fct_daily_demand` | `order_date`, `country`, `units_sold`, `revenue`, `order_lines` | internal | Aggregates; the smallest cell is one product, one country, one day |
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
| **pii.contact** | `toes_bronze.shipping_details` only (and its files in the bucket) |
| **unclassified** | `review.r_desc`, `review.title`, `product.p_desc`, in bronze, silver (`stg_review`, `stg_product`) and the warehouse (`review`, `product_c`) |
| **pii.pseudonym** | `buyer_id` in 9 tables, `c_id`, `address_id`, `session_id` in bronze and silver; none in gold |

## Access matrix

Three roles. `read` means select the column; nobody but the pipeline writes.

| Role | Who, today | public | internal | pii.pseudonym | pii.contact | unclassified |
|---|---|---|---|---|---|---|
| **Analyst** | the shop's analysts (none has an account yet) | read | read | no | no | no |
| **ML service account** | the ML team's job reading `fct_daily_demand` (does not exist yet: we cannot create service accounts) | read | read | no | no | no |
| **Engineer** | the five of us, `user:…@albertschool.com` | read | read | read | read | read |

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
same thing yet: today every editor of the class project can read every column
here, through the project-wide roles ([infra/iam.md](../infra/iam.md)). Step
10.2 enforces what it can (policy tags on two columns, one grant narrowed) and
lists the rest as gaps below.

## Gaps between the matrix and reality

To be filled by step 10.2, one line per rule we could not enforce and why.
