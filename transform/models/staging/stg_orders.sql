-- One row per order, from Airbyte and from the scheduled extractor (step 7); the latest copy wins.
with copies as (
    select order_id, buyer_id, payment_id, order_date, _airbyte_extracted_at as extracted_at, ingest_date
    from {{ source('bronze', 'orders') }}
    union all
    select order_id, buyer_id, payment_id, order_date, _extracted_at, date(_extracted_at)
    from {{ source('bronze', 'extract_day_orders') }}
)

select *
from copies
qualify row_number() over (partition by order_id order by extracted_at desc) = 1
