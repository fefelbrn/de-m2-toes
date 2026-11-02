-- One row per address: its customer, and whether it is their default one ('1'/'0' in the source).
select
    address_id,
    c_id,
    is_default = '1' as is_default,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'customer_shipping') }}
qualify row_number() over (partition by address_id order by _airbyte_extracted_at desc) = 1
