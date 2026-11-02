-- One row per order line (order, product); the latest Airbyte copy wins.
select
    concat(cast(order_id as string), '-', p_id) as order_line_id,
    order_id,
    p_id,
    qty,
    price_at_purchase,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'order_items') }}
qualify row_number() over (partition by order_id, p_id order by _airbyte_extracted_at desc) = 1
