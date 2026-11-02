{% docs src_bronze %}
Bronze read in place: external tables in `toes_bronze` over the Airbyte files (`bronze/postgres/<table>/`) and the clickstream consumer's files (`bronze/clickstream/`). Every path is at least once (ADR-0003), so staging deduplicates.
{% enddocs %}

{% docs src_orders %}
Orders from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_order_items %}
Order lines from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_product %}
Products from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_review %}
Reviews from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_product_reviews %}
Review to product link from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_customer_shipping %}
Customer to address link from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_shipping_details %}
Addresses from PostgreSQL, through Airbyte.
{% enddocs %}

{% docs src_clickstream %}
Clickstream events from Kafka, landed by `ingestion/consume_clickstream.py`.
{% enddocs %}

{% docs stg_orders %}
One row per order, deduplicated on `order_id`; `discount_id` (always null) dropped.
{% enddocs %}

{% docs stg_order_items %}
One row per order line, deduplicated on order and product; the lines of the test products listed in the `test_product_ids` var are left out.
{% enddocs %}

{% docs stg_product %}
One row per product, deduplicated on `p_id`; `qty` renamed `stock`; the test rows listed in the `test_product_ids` var are left out.
{% enddocs %}

{% docs stg_review %}
One row per review, deduplicated on `review_id`; blank texts as null.
{% enddocs %}

{% docs stg_product_reviews %}
One row per review with the product it is about.
{% enddocs %}

{% docs stg_customer_shipping %}
One row per address with its customer and the default flag as a boolean.
{% enddocs %}

{% docs stg_shipping_details %}
One row per address, country only: the other address columns are personal data no model needs.
{% enddocs %}

{% docs stg_clickstream %}
One row per event, deduplicated on `event_id`; timestamps cast, `items` parsed as JSON.
{% enddocs %}
