{% docs ac1_each_order_counted_once %}
Analysts: each order counted once. The orders kept by the content rule are exactly the orders outside the copied id range: no copy counted, no real order lost.
{% enddocs %}

{% docs ac2_one_revenue_figure %}
Analysts: one revenue figure. The fact's total revenue equals the same orders' revenue summed straight from silver, within one euro of rounding.
{% enddocs %}

{% docs ac3_no_personal_data_in_gold %}
Everyone who reads gold: no identifier, contact detail, free text or secret in any gold column.
{% enddocs %}

{% docs ac4_site_and_database_agree %}
Analysts: the shop and the database agree. Each `order_placed` amount from the clickstream equals that order's revenue from PostgreSQL.
{% enddocs %}

{% docs ac5_no_missing_day %}
ML team: every day from the first to the last sale is in the calendar, days without sales included.
{% enddocs %}

{% docs ac6_country_known %}
ML team: the country is known for at least 99% of order lines.
{% enddocs %}

{% docs ac7_no_unexplained_free_sale %}
Analysts: order lines at zero price are reported (warning) until someone explains them.
{% enddocs %}
