{% docs assert_fct_daily_demand_grain %}
The fact's grain: one row per day, product and country, never two.
{% enddocs %}

{% docs assert_fct_daily_demand_no_fan_out %}
The fact sums exactly the order lines of `int_order_lines`: same units, same number of lines.
{% enddocs %}

{% docs row_checks %}
Every `not_null` and `unique` check of one model in a single query, one scan of the table. Replaces one query per column and rule, each billed at BigQuery's 10 MiB minimum (step 9.2). A failing row names the rule and the column, e.g. `not_null__p_id`.
{% enddocs %}