{% docs assert_fct_daily_demand_grain %}
The fact's grain: one row per day, product and country, never two.
{% enddocs %}

{% docs assert_fct_daily_demand_no_fan_out %}
The fact sums exactly the order lines of `int_order_lines`: same units, same number of lines.
{% enddocs %}
