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
