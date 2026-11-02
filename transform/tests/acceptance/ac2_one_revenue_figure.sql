-- AC2: one revenue figure: the fact's revenue equals the revenue of the same orders summed straight from silver.
with fact as (
    select sum(revenue) as revenue from {{ ref('fct_daily_demand') }}
),

silver as (
    select sum(qty * price_at_purchase) as revenue
    from {{ ref('stg_order_items') }}
    join {{ ref('stg_orders') }} using (order_id)
    where order_id not between {{ var('twin_offset') }} + 1 and 2 * {{ var('twin_offset') }}
)

-- The fact rounds each row to the cent: allow one euro over the whole history.
select fact.revenue as fact_revenue, silver.revenue as silver_revenue
from fact cross join silver
where abs(fact.revenue - silver.revenue) > 1
