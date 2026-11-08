# dbt: silver and gold

The dbt project `toes` turns bronze into silver (step 5.1) and gold (step 5.2). dbt-core 1.12.6, dbt-bigquery 1.12.1, BigQuery project `data-engineering-i2`, europe-west1.

| Layer | Dataset | Models | Built as |
|---|---|---|---|
| Sources | `toes_bronze` | external tables from [warehouse/01_bronze_external.sql](../warehouse/01_bronze_external.sql) | (not built by dbt) |
| Silver | `toes_silver` | `models/staging/stg_*`, one per source; `seeds/categories`; `models/intermediate/int_order_lines` | views; the seed and `int_order_lines` as tables |
| Gold | `toes_gold` | `models/marts/`: `fct_order_items`, `fct_daily_demand`, `dim_product`, `dim_country`, `dim_date` | tables |

## Run it

```bash
pip install -r transform/requirements.txt
gcloud auth application-default login     # dbt uses your own login, no key file
cd transform
dbt debug --profiles-dir .                # connection check
dbt source freshness --profiles-dir .     # is bronze recent enough?
dbt build --profiles-dir .                # seed, silver, gold, and every test
```

`profiles.yml` is committed: it holds no secret (`method: oauth`), and it caps every query at 1 GiB billed, as [ADR-0004](../docs/adr/0004-warehouse-pricing.md) asks.

## Owner

Every model carries its owner, set once in `dbt_project.yml`, so whoever takes over knows whom to ask:

- **In dbt docs** (`meta`): `owner: Féliz Luberne`, `owner_github: fefelbrn`, `owner_since: 2026-11-02`.
- **On the table in BigQuery** (labels, Details tab): `owner=feliz-luberne`, `owner_since=2026-11-02`, `managed_by=dbt`, `layer=silver`. Label values allow only lower case, digits, `-` and `_`.

A folder's `+labels` replace the project's instead of merging with them, so each layer (staging, then gold) sets all four. A change of owner is one edit in `dbt_project.yml`, with the new date.

## Sources and freshness

Eight sources, `models/sources.yml`:

| Source | Fresh by | Warn after | Error after | Why these limits |
|---|---|---|---|---|
| Seven Airbyte tables (`orders`, `order_items`, `product`, `review`, `product_reviews`, `customer_shipping`, `shipping_details`) | `_airbyte_extracted_at` | 24 h | 72 h | Airbyte syncs once a day; a weekend without a sync is an error |
| `clickstream` | `emitted_at` | 1 h | 24 h | The consumer writes every 30 s while it runs; an hour of silence means it stopped |

`customer` and `payment_details` are in the bucket (Airbyte, secret columns left out) but are not sources: no model needs a name, an email or a card, and no external table points at them.

## One staging model per source

Each model does the same four things, and nothing else:

1. **Deduplicates on the table's key**, latest Airbyte copy first (`qualify row_number() ... = 1`). Airbyte's `>=` cursor reads the last row again at every sync; on 2026-11-02 bronze held 224,137 rows of `orders` for 224,133 orders.
2. **Renames** where the source name misleads: `product.qty` is the stock, not units sold, so it becomes `stock`; `r_desc` becomes `review_text`.
3. **Casts** what bronze kept as text: `is_default` (`'1'`/`'0'`) to a boolean, the clickstream timestamps to `TIMESTAMP`, `items` to `JSON`.
4. **Drops** what no model needs: constant columns (`discount_id`, `seller_product_flag`), and the personal columns of `shipping_details` (street, city, state, zip, phone). Only `country` goes on.

| Model | Key (tested unique and not null) |
|---|---|
| `stg_orders` | `order_id` |
| `stg_order_items` | `order_line_id` (order and product) |
| `stg_product` | `p_id` |
| `stg_review` | `review_id` |
| `stg_product_reviews` | `review_id` |
| `stg_customer_shipping` | `address_id` |
| `stg_shipping_details` | `address_id` |
| `stg_clickstream` | `event_id` |

The links between tables (`order_items` to `orders`, `product_reviews` to `review`, `customer_shipping` to `shipping_details`) are tested with severity `warn`: Airbyte syncs the tables one after another, so a line can arrive a sync before its order.

**What staging does not do:** the business duplicates. Each order up to 111,322 has a twin at `order_id + 111,322`: same buyer, payment and lines on every pair, but the same date on only 19.5% of them (the copy is dated 0 to 4 days later). Silver keeps both; which one counts is a gold rule (step 5.2).

Every model has its description in `docs.md` and its columns and tests in `schema.yml`, in the same folder.

## Gold: the daily-demand star (step 5.2)

The star of [docs/model/star-daily-demand.md](../docs/model/star-daily-demand.md), built on 2026-11-02:

| Model | Rows | Grain |
|---|---|---|
| `fct_daily_demand` | 206,075 | one product, one country, one day: `units_sold`, `revenue`, `order_lines`. Partitioned by month of `order_date`, clustered by `p_id`, `country` (step 4) |
| `dim_product` | 42,858 | one product, with its category from the `categories` seed (Airbyte does not sync `category`) |
| `dim_country` | 7 | the six countries of the shipping addresses, plus `Unknown` |
| `dim_date` | 1,102 | every day from the first order (2023-09-15) to the last, sales or not |

Everything delicate happens once, in `int_order_lines` (206,957 lines):

- **The source's copied orders are left out.** Orders 111,323 to 222,644 repeat orders 1 to 111,322: same buyer, payment and lines on all 111,322 pairs, dated 0 to 4 days later. Kept, they would double every historical sale. The rule compares buyer, payment and lines with the order `twin_offset` ids earlier (a var, 111,322); it does not cut an id range.
- **Fan-out:** a customer has two addresses. Only the default one is joined; a test on `stg_customer_shipping` checks there is at most one per customer, and `order_line_id` stays unique after every join.
- **Country `Unknown`** for the 29 lines whose buyer has no address yet (new customers from the load generator), so no sale is dropped.
- **Test rows:** `ZZZFL` ("Demo kettle", inserted by hand for a course exercise) is left out in `stg_product` and its order lines in `stg_order_items`, through the `test_product_ids` var: neither the product nor its sales reach gold.

Two singular tests in `tests/` guard the fact: `assert_fct_daily_demand_grain` (no day, product and country twice) and `assert_fct_daily_demand_no_fan_out` (the fact's units and lines equal those of `int_order_lines`).

`int_order_lines` is a table, not a view: as a view, `dim_date` read 173.6 MiB to find its first and last day; as a table, 1.7 MB.

## Docker image (issue 6.1)

`toes-dbt`, in the class registry `europe-west1-docker.pkg.dev/data-engineering-i2/dataeng`, built by [`scripts/build_image.sh`](../scripts/build_image.sh) and tagged with the last commit that changed it; the same commit always gives the same digest ([docs/reproduce.md](../docs/reproduce.md)). It holds the project (`dbt_project.yml`, `profiles.yml`, `models/`, `seeds/`, `tests/`) and dbt, every library pinned in `requirements.lock`; `target/`, `logs/` and `.user.yml` stay out (`.dockerignore`).

```bash
scripts/build_image.sh transform --push    # build reproducibly, tag with the commit, push
REG=europe-west1-docker.pkg.dev/data-engineering-i2/dataeng
TAG=769b4d9
# The dbt command is the argument; `build` by default.
docker run --rm --platform linux/amd64 \
  -v ~/.config/gcloud/application_default_credentials.json:/creds/adc.json:ro \
  -e GOOGLE_APPLICATION_CREDENTIALS=/creds/adc.json \
  $REG/toes-dbt:$TAG source freshness
```

- **No secret in the image:** `profiles.yml` uses oauth, and the Google login is mounted read-only at run time. The job runs as user `job`, not root.
- **No git in the image:** `dbt debug` reports `git [ERROR]`, because dbt uses git only to download packages (`dbt deps`) and the project has none. Adding git would cost about 40 MB for nothing; `dbt debug --connection` checks the connection alone.

Checked on 2026-11-02 with `toes-dbt:e0f52c1` (283 MB): `dbt debug` in the container, `Connection test: [OK connection ok]`.
