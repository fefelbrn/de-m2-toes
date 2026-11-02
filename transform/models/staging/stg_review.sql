-- One row per review, latest copy; blank texts become null, seller_product_flag (always S) dropped.
select
    review_id,
    buyer_id,
    rating,
    nullif(trim(title), '') as title,
    nullif(trim(r_desc), '') as review_text,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'review') }}
qualify row_number() over (partition by review_id order by _airbyte_extracted_at desc) = 1
