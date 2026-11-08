-- One row per order line: the finest grain analysts can read. buyer_id stops in silver: gold holds no personal column.
{{ config(
    partition_by={'field': 'order_date', 'data_type': 'date', 'granularity': 'month'},
    cluster_by=['p_id', 'country']
) }}

select
    order_line_id,
    order_id,
    order_date,
    p_id,
    country,
    qty,
    price_at_purchase,
    line_revenue
from {{ ref('int_order_lines') }}
