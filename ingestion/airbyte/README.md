# Airbyte connection: company PostgreSQL → bronze

Issue 3.1 (#44). Airbyte runs locally with `abctl`; the connection copies the company database into the group bucket once a day.

## Configuration

| Setting | Value |
|---|---|
| Source | PostgreSQL 17, database `marketplace`, reached from Airbyte as `host.docker.internal:5432` |
| Destination | Cloud Storage `gs://data-engineering-i2-toes-futcn`, folder `bronze/postgres/`, Parquet |
| Destination credentials | HMAC key of a user account (service account HMAC keys are blocked by the organisation policy) |
| Sync mode | Incremental · Append on every stream |
| Cursor | The table's integer id (`c_id`, `order_id`, `review_id`, …): the tables have no `updated_at` |
| Schedule | Every 24 hours |
| Layout | `bronze/postgres/<table>/ingest_date=YYYY-MM-DD/<n>.parquet` |

No secret is stored in this repository: the database password and the HMAC secret only live in Airbyte.

## Streams and deselected columns

Nine streams: the seven the brief asks for (`orders`, `order_items`, `review`, `product_reviews`, `product`, `customer_shipping`, `shipping_details`), plus `customer` and `payment_details`, which the step-2 export left out.

| Stream | Deselected | Why |
|---|---|---|
| `customer` | `pwd` | password |
| `payment_details` | `card_no`, `cvv` | card data |

`phone` (in `customer` and `shipping_details`) is kept: it is personal data, not a secret, and is classified in step 10.

Screenshots of the Schema tab, taken on 2026-10-27; every stream shows its sync mode and cursor:

| Screenshot | Streams | What it shows |
|---|---|---|
| [schema-customer.png](schema-customer.png) | `customer`, `customer_shipping` | `pwd` unchecked |
| [schema-orders.png](schema-orders.png) | `order_items`, `orders` | |
| [schema-payment_details.png](schema-payment_details.png) | `payment_details`, `product` | `card_no` and `cvv` unchecked |
| [schema-reviews.png](schema-reviews.png) | `product_reviews`, `review` | |
| [schema-shipping_details.png](schema-shipping_details.png) | `shipping_details` | `phone` kept |

## Extra columns

Airbyte adds four columns to every row: `_airbyte_raw_id`, `_airbyte_extracted_at`, `_airbyte_generation_id`, `_airbyte_meta`. They are kept in bronze; silver uses `_airbyte_extracted_at` to deduplicate.

## Load checked on 2026-10-27

Rows in bronze (the re-read row explained below aside) against `select count(*)` in PostgreSQL, after the first complete load:

| Table | Bronze | PostgreSQL |
|---|---|---|
| `customer` | 130,800 | 130,800 |
| `customer_shipping` | 200,001 | 200,001 |
| `order_items` | 409,973 | 409,973 |
| `orders` | 223,424 | 223,424 |
| `payment_details` | 100,000 | 100,000 |
| `product` | 42,859 | 42,859 |
| `product_reviews` | 111,322 | 111,322 |
| `review` | 111,322 | 111,322 |
| `shipping_details` | 200,001 | 200,001 |

The files hold no `pwd`, `card_no` or `cvv` column (read with `pyarrow`).

Each later sync adds one row per table that is already in bronze: the cursor filter is `id >= last value`, so the last row is read again. Delivery is at least once; silver removes the duplicates. The id cursor also misses updates and deletes in the source. Both points, and the incidents of the first load, go in `docs/ingestion-failure-modes.md` (issue 3.4).
