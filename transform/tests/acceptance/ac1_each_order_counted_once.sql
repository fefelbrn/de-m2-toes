-- AC1: every real order is counted once and no copy is: the orders kept by the content rule
-- must be exactly the orders with lines outside the copied id range. Lists the orders on one side only.
with kept as (
    select distinct order_id from {{ ref('int_order_lines') }}
),

expected as (
    select distinct order_id
    from {{ ref('stg_order_items') }}
    join {{ ref('stg_orders') }} using (order_id)
    where order_id not between {{ var('twin_offset') }} + 1 and 2 * {{ var('twin_offset') }}
)

select coalesce(kept.order_id, expected.order_id) as order_id,
       if(kept.order_id is null, 'real order lost', 'copy counted') as problem
from kept
full outer join expected using (order_id)
where kept.order_id is null or expected.order_id is null
