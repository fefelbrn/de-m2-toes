-- One row per order line with its date and country; the source's copied orders are left out.
with orders as (
    select * from {{ ref('stg_orders') }}
),

lines as (
    select * from {{ ref('stg_order_items') }}
),

-- Each order as one string of its lines, product:qty:price sorted by product, to compare two orders at once.
order_content as (
    select
        order_id,
        string_agg(concat(p_id, ':', cast(qty as string), ':', cast(price_at_purchase as string)), ',' order by p_id) as content
    from lines
    group by order_id
),

-- A copy: the order twin_offset ids earlier has the same buyer, payment and lines.
twins as (
    select copy.order_id
    from orders as copy
    join orders as original on original.order_id = copy.order_id - {{ var('twin_offset') }}
    join order_content as copy_content on copy_content.order_id = copy.order_id
    join order_content as original_content on original_content.order_id = original.order_id
    where copy.buyer_id is not distinct from original.buyer_id
      and copy.payment_id is not distinct from original.payment_id
      and copy_content.content = original_content.content
),

-- Default address only: a customer has two addresses, joining both would count every line twice.
countries as (
    select addresses.c_id, details.country
    from {{ ref('stg_customer_shipping') }} as addresses
    join {{ ref('stg_shipping_details') }} as details using (address_id)
    where addresses.is_default
)

select
    lines.order_line_id,
    lines.order_id,
    lines.p_id,
    orders.buyer_id,
    orders.order_date,
    coalesce(countries.country, 'Unknown') as country,
    lines.qty,
    lines.price_at_purchase,
    lines.qty * lines.price_at_purchase as line_revenue
from lines
join orders using (order_id)
left join countries on countries.c_id = orders.buyer_id
where lines.order_id not in (select order_id from twins)
