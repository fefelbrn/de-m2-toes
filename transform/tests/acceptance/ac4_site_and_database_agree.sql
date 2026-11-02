-- AC4: the shop and the database tell the same sale: each order_placed event's amount equals
-- that order's revenue in silver. Orders Airbyte has not synced yet are skipped.
with events as (
    select order_id, amount
    from {{ ref('stg_clickstream') }}
    where event_type = 'order_placed'
),

orders as (
    select order_id, round(sum(line_revenue), 2) as revenue
    from {{ ref('int_order_lines') }}
    group by order_id
)

select events.order_id, events.amount, orders.revenue
from events
join orders using (order_id)
where abs(events.amount - orders.revenue) >= 0.01
