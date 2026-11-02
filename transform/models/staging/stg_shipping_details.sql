-- One row per address, country only: street, city, state, zip and phone stay in bronze (personal data, unused).
select
    address_id,
    country,
    _airbyte_extracted_at as extracted_at,
    ingest_date
from {{ source('bronze', 'shipping_details') }}
qualify row_number() over (partition by address_id order by _airbyte_extracted_at desc) = 1
