-- One row per review: the product it is about.
select
    review_id,
    p_id,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'product_reviews') }}
qualify row_number() over (partition by review_id order by _airbyte_extracted_at desc) = 1
