-- One row per product, latest copy, test rows left out; qty is the stock, renamed so it is not read as units sold.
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
-- A null p_id is kept, so the not_null test still sees it.
where p_id is null or p_id not in unnest({{ var('test_product_ids') }})
qualify row_number() over (partition by p_id order by _airbyte_extracted_at desc) = 1
