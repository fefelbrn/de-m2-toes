-- AC7: no sale at zero price goes unnoticed: lists them as a warning, they do not block the build.
{{ config(severity='warn') }}

select order_line_id, order_id, p_id, order_date, qty, price_at_purchase
from {{ ref('int_order_lines') }}
where price_at_purchase <= 0
