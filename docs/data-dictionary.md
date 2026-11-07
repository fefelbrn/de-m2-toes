# Data dictionary, v1

Every table landed in bronze, `gs://data-engineering-i2-toes-futcn/bronze/<table>/ingest_date=YYYY-MM-DD/`,
from the company export (Albert's Marketplace, release v1.0.0), first landed on
2026-10-20.

**Type.** Bronze stores every value as the exact string the export wrote
([ADR-0002](adr/0002-bronze-layout.md)), so every column is `STRING` in bronze.
The *intended type* column is what silver will cast it to.

**Personal data.** One of:

- **Secret**: credentials or card data. Never ingested.
- **Yes**: identifies or locates a person directly (name, address, phone).
- **Pseudonymous**: an identifier that points to a person through another table.
- **Possible**: free text a person wrote, which may contain anything.
- **No**.

`unnamed_0` is the export's unnamed index column, kept and given a name.

## Tables holding secrets: what is landed and what is not

The step 2 export left both tables out. **Airbyte (issue 3.1) lands both**, with
the secret columns deselected in the connection: what is in bronze is the rest,
under `bronze/postgres/customer/` and `bronze/postgres/payment_details/`. No
external table reads them. This section said "not landed" until 2026-11-07,
when the erasure test of step 10.3 found the files
([governance.md](governance.md#files-no-table-reads)).

| Table | Column | Intended type | Meaning | Personal data | In bronze? |
|---|---|---|---|---|---|
| `customer` | `c_id` | string | Customer identifier | Pseudonymous | Yes, Airbyte |
| | `fname`, `lname` | string | First and last name | Yes | **Yes, Airbyte** |
| | `phone` | string | Phone number | Yes | **Yes, Airbyte** |
| | `email` | string | Email address | Yes | **Yes, Airbyte** |
| | `pwd` | string | Account password | **Secret** | No: deselected in Airbyte |
| `payment_details` | `payment_id` | integer | Payment method identifier | Pseudonymous | Yes, Airbyte |
| | `card_no` | string | Card number | **Secret** | No: deselected in Airbyte |
| | `cvv` | string | Card security code | **Secret** | No: deselected in Airbyte |
| | `expiry_date` | string | Card expiry date | Yes (card data) | **Yes, Airbyte** |
| | `billing_address` | string | Billing address | Yes | **Yes, Airbyte** |

So no secret reaches bronze (`pwd`, `card_no`, `cvv`: evidence in
[ingestion/airbyte/](../ingestion/airbyte/)), but names, e-mail addresses, phone
numbers, card expiry dates and billing addresses do. They are classified
`pii.contact` in [governance.md](governance.md), and found and erased by
[runbooks/erasure.md](runbooks/erasure.md).

## Orders and payments

| Table | Column | Intended type | Meaning | Personal data |
|---|---|---|---|---|
| `orders` (222,644 rows) | `unnamed_0` | integer | Export index | No |
| | `order_id` | integer | Order identifier. Each original (`<= 111322`) has a duplicated twin | No |
| | `buyer_id` | string | Customer who placed the order | Pseudonymous |
| | `discount_id` | integer | Discount code used. Empty on every row | No |
| | `payment_id` | integer | Payment method used | Pseudonymous |
| | `order_date` | date | Day the order was placed | No |
| `order_items` (408,560) | `order_id` | integer | Order the line belongs to | No |
| | `p_id` | string | Product | No |
| | `qty` | integer | Units ordered | No |
| | `price_at_purchase` | numeric | Unit price paid | No |
| `payment` (222,644) | `transaction_id` | string | Payment transaction | No |
| | `order_id` | integer | Order paid | No |
| | `payment_id` | integer | Payment method used | Pseudonymous |
| | `amount` | numeric | Amount paid | No |
| | `method` | string | Payment method. Always `Credit Card` | No |
| | `status` | string | Always `completed` | No |
| | `created_at` | timestamp | When the payment was made | No |
| `customer_payment` (100,000) | `unnamed_0` | integer | Export index | No |
| | `payment_id` | integer | Payment method | Pseudonymous |
| | `c_id` | string | Customer who owns it | Pseudonymous |
| | `is_default` | boolean | Default payment method. Always `1` | No |
| `discount` (0 rows) | `unnamed_0`, `discount_id`, `discount_name`, `d_desc`, `discount_amt` | | Discount codes. Empty in this export | No |
| `returns` (0 rows) | `unnamed_0`, `return_id`, `buyer_id`, `p_id`, `order_id` | | Returned products. Empty in this export | `buyer_id`: Pseudonymous |

## Customers and addresses

| Table | Column | Intended type | Meaning | Personal data |
|---|---|---|---|---|
| `buyer` (100,000) | `unnamed_0` | integer | Export index | No |
| | `buyer_id` | string | Customer who has bought | Pseudonymous |
| `customer_shipping` (200,001) | `unnamed_0` | integer | Export index | No |
| | `address_id` | integer | Address | Pseudonymous |
| | `c_id` | string | Customer | Pseudonymous |
| | `is_default` | boolean | Default shipping address (one per customer) | No |
| `shipping_details` (200,001) | `unnamed_0` | integer | Export index | No |
| | `address_id` | integer | Address | Pseudonymous |
| | `street_address` | string | Street and number | **Yes** |
| | `city` | string | City | **Yes** |
| | `state` | string | Region (83 values) | **Yes** |
| | `zip` | string | Postcode | **Yes** |
| | `country` | string | Country (6 values) | **Yes** |
| | `phone` | string | Phone number, with leading zero | **Yes** |
| `subscription` (50,091) | `unnamed_0` | integer | Export index | No |
| | `subscription_id` | integer | Subscription | No |
| | `c_id` | string | Subscribed customer | Pseudonymous |
| | `start_date`, `end_date` | date | Subscription period | No |
| `wishlist_item` (24,810) | `unnamed_0` | integer | Export index | No |
| | `product_id` | string | Product wished for (same values as `p_id`) | No |
| | `buyer_id` | string | Customer | Pseudonymous |
| `cart` (0 rows) | `unnamed_0`, `cart_id`, `buyer_id`, `total_qty`, `total_price` | | Shopping carts. Empty in this export | `buyer_id`: Pseudonymous |
| `cart_items` (0 rows) | `unnamed_0`, `cart_id`, `p_id`, `qty` | | Cart lines. Empty in this export | No |

## Products and sellers

| Table | Column | Intended type | Meaning | Personal data |
|---|---|---|---|---|
| `product` (42,858) | `unnamed_0` | integer | Export index | No |
| | `p_id` | string | Product identifier | No |
| | `p_name`, `p_desc` | string | Name and description | No |
| | `price` | numeric | Current list price | No |
| | `qty` | integer | Stock | No |
| | `category_id` | integer | Category (1 or 2) | No |
| `category` (2) | `unnamed_0`, `category_id`, `name`, `c_desc` | | `All Beauty`, `Premium Beauty` | No |
| `product_images` (186,837) | `unnamed_0` | integer | Export index | No |
| | `p_id` | string | Product | No |
| | `p_image` | string | Image URL | No |
| `daily_deals` (0 rows) | `p_id`, `deal_date`, `discount` | | Daily deals. Empty in this export | No |
| `seller` (30,766) | `unnamed_0` | integer | Export index | No |
| | `seller_id` | string | Seller | No |
| | `seller_type` | string | `marketplace` or `third_party_seller` | No |
| | `seller_name` | string | Seller name. Empty on every row | Yes, if filled (a seller can be a person) |
| `seller_products` (46,593) | `unnamed_0`, `seller_id`, `p_id` | | Which seller lists which product | No |

## Reviews

| Table | Column | Intended type | Meaning | Personal data |
|---|---|---|---|---|
| `review` (111,322) | `unnamed_0` | integer | Export index | No |
| | `review_id` | integer | Review | No |
| | `buyer_id` | string | Customer who wrote it | Pseudonymous |
| | `r_desc` | string | Review text. 14 empty, 110 a single space | **Possible** (free text) |
| | `title` | string | Review title | **Possible** (free text) |
| | `rating` | integer | 1 to 5 | No |
| | `seller_product_flag` | string | Always `S` | No |
| `product_reviews` (111,322) | `unnamed_0`, `p_id`, `review_id` | | Which product each review is about | No |
| `seller_reviews` (111,322) | `unnamed_0`, `seller_id`, `review_id` | | Which seller each review is about | No |
| `review_images` (119,382) | `unnamed_0` | integer | Export index | No |
| | `review_id` | integer | Review | No |
| | `review_img` | string | Image URL posted with the review | **Possible** (a customer's photo) |

## Shipping

| Table | Column | Intended type | Meaning | Personal data |
|---|---|---|---|---|
| `shipment` (408,560) | `unnamed_0` | integer | Export index | No |
| | `shipping_id` | integer | Shipment | No |
| | `order_id`, `p_id` | | Order line shipped | No |
| | `carrier_id` | integer | Carrier | No |
| | `shipment_type` | string | Always `NP` | No |
| | `status` | string | `delivered`, `in_transit` or `processing` | No |
| | `est_delivery_date` | date | Promised delivery date | No |
| | `actual_delivery_date` | date | Delivery date. Empty while not delivered (3,881 rows) | No |
| `carrier` (4) | `unnamed_0`, `carrier_id`, `carrier_name` | | Four carriers, by name | No |

## Clickstream events (issue 3.4)

From the Kafka topic `clickstream`, landed by [ingestion/consume_clickstream.py](../ingestion/consume_clickstream.py) in `bronze/clickstream/emitted_date=YYYY-MM-DD/`, one row per event. The contract is [ingestion/clickstream.schema.json](../ingestion/clickstream.schema.json), version 1. Unlike the export, these columns keep the types the JSON carries; the timestamps stay strings, as sent.

| Column | Type in bronze | Meaning | Personal data |
|---|---|---|---|
| `event_id` | string (UUID) | Unique per event; the key silver deduplicates on | No |
| `event_type` | string | `product_viewed`, `added_to_cart` or `order_placed` | No |
| `schema_version` | integer | Version of the event's contract; `1` today | No |
| `event_time` | string, ISO 8601 UTC | When the action happened, on the simulator's clock (about 40 days behind real time). Use it for business dates | No |
| `emitted_at` | string, ISO 8601 UTC | When the event was sent, real time. The bronze partition key | No |
| `session_id` | string (UUID) | One shopping visit: links the events of one person's visit | **Pseudonymous**: it ties a browsing path to one person, and to a name through `buyer_id` |
| `buyer_id` | string | The shopper, same id as `buyer.buyer_id` and `orders.buyer_id` | **Pseudonymous**: points to a customer, so to a name, phone and address through `customer` |
| `p_id` | string | Product viewed or added (`product_viewed`, `added_to_cart`) | No |
| `qty` | integer | Units added (`added_to_cart`) | No |
| `price` | float | Unit price shown (`product_viewed`, `added_to_cart`) | No |
| `order_id` | integer | Order created (`order_placed`), same id as `orders.order_id` | No |
| `payment_method` | string | `Credit Card` or `PayPal` (`order_placed`) | No |
| `amount` | float | Order total (`order_placed`) | No |
| `currency` | string | ISO code, `EUR` (`order_placed`) | No |
| `items` | string (JSON) | Order lines `[{p_id, qty, price}]` (`order_placed`) | No |
| `kafka_partition`, `kafka_offset` | integer | Where the event was read in Kafka; added by the consumer | No |

Rejected events land in `bronze/_dlq/clickstream/failed_date=YYYY-MM-DD/*.jsonl`, one JSON object per line: `raw` (the message as received, which may hold a `buyer_id`: **Pseudonymous**), `reason`, `failed_at`, `topic`, `partition`, `offset`.

## Bronze has four shapes

Silver must know which path wrote a file, because each one leaves a different shape.

| Path in the bucket | Written by | Types | Extra columns |
|---|---|---|---|
| `bronze/<table>/ingest_date=…/` | `ingestion/batch/export_to_bronze.py` (step 2, CSV export) | every column a string (ADR-0002) | `unnamed_0`, the export's index |
| `bronze/postgres/<table>/ingest_date=…/` | Airbyte (issue 3.1), nine tables | PostgreSQL's types | `_airbyte_raw_id`, `_airbyte_extracted_at`, `_airbyte_meta`, `_airbyte_generation_id` |
| `bronze/extract/orders/ingest_date=…/` | `ingestion/extract_orders.py` (issue 3.2) | PostgreSQL's types | none: the file name `orders_<first>-<last>` gives the id range |
| `bronze/clickstream/emitted_date=…/` | `ingestion/consume_clickstream.py` (issue 3.3) | the JSON's types, timestamps as strings | `kafka_partition`, `kafka_offset` |

`orders` therefore exists three times in bronze (export, Airbyte, extractor). Silver picks one path per table and says which.
