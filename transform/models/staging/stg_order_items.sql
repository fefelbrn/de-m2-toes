-- One row per order line (order, product), from Airbyte and from the scheduled extractor (step 7);
-- the latest copy wins, lines of test products left out.
with copies as (
    select order_id, p_id, qty, price_at_purchase, _airbyte_extracted_at as extracted_at, ingest_date
    from {{ source('bronze', 'order_items') }}
    union all
    select order_id, p_id, qty, price_at_purchase, _extracted_at, date(_extracted_at)
    from {{ source('bronze', 'extract_day_order_items') }}
)

select
    concat(cast(order_id as string), '-', p_id) as order_line_id,
    order_id,
    p_id,
    qty,
    price_at_purchase,
    extracted_at,
    ingest_date
from copies
-- A null p_id is kept, so the not_null test still sees it.
where p_id is null or p_id not in unnest({{ var('test_product_ids') }})
qualify row_number() over (partition by order_id, p_id order by extracted_at desc) = 1
