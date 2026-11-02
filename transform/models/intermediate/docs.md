{% docs int_order_lines %}
One row per order line with its order date and the buyer's country. Orders the source copied (same buyer, payment and lines as the order `twin_offset` ids earlier) are left out; the country comes from the default address only, so no line is counted twice.
{% enddocs %}
