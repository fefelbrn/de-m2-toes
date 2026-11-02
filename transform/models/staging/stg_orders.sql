-- One row per order: Airbyte re-reads the last row at each sync, the latest copy wins.
select
    order_id,
    buyer_id,
    payment_id,
    order_date,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'orders') }}
qualify row_number() over (partition by order_id order by _airbyte_extracted_at desc) = 1
