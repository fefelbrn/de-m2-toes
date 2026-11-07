{% docs dim_product %}
One row per product with its category name. The current list price, not the price paid.
{% enddocs %}

{% docs dim_country %}
One row per country of a shipping address, default or not, plus Unknown for buyers without one.
{% enddocs %}

{% docs dim_date %}
One row per day from the first to the last order, with year, quarter, month, week and weekend flag.
{% enddocs %}

{% docs fct_daily_demand %}
One row per product, country and day, from `int_order_lines`: units sold, revenue, order lines. Partitioned by month of `order_date`, clustered by `p_id` and `country`, as in step 4.
{% enddocs %}

{% docs fct_order_items %}
One row per order line, from `int_order_lines`: the order, its date, the product, the buyer's country, quantity, price paid and line revenue. GRAIN: (order_line_id). The source's copied orders are already left out, and `buyer_id` is not carried: gold holds no personal column. Partitioned by month of `order_date`, clustered by `p_id` and `country`, like `fct_daily_demand`, which sums it per day, product and country.
{% enddocs %}
