-- One row per order line (order, product); the latest Airbyte copy wins, lines of test products left out.
select
    concat(cast(order_id as string), '-', p_id) as order_line_id,
    order_id,
    p_id,
    qty,
    price_at_purchase,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'order_items') }}
-- A null p_id is kept, so the not_null test still sees it.
where p_id is null or p_id not in unnest({{ var('test_product_ids') }})
qualify row_number() over (partition by order_id, p_id order by _airbyte_extracted_at desc) = 1
