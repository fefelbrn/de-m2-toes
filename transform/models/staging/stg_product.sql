-- One row per product, latest copy; qty is the stock, renamed so it is not read as units sold.
select
    p_id,
    p_name,
    p_desc,
    price,
    qty as stock,
    category_id,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'product') }}
qualify row_number() over (partition by p_id order by _airbyte_extracted_at desc) = 1
