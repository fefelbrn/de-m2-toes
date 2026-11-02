-- One row per product, country and day: what the ML team forecasts from.
{{ config(
    partition_by={'field': 'order_date', 'data_type': 'date', 'granularity': 'month'},
    cluster_by=['p_id', 'country']
) }}

select
    order_date,
    p_id,
    country,
    sum(qty) as units_sold,
    round(sum(line_revenue), 2) as revenue,
    count(*) as order_lines
from {{ ref('int_order_lines') }}
group by order_date, p_id, country
