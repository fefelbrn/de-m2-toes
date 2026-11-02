-- One row per country of a default address, plus Unknown for buyers without one.
select distinct country
from {{ ref('stg_shipping_details') }}
union distinct
select 'Unknown'
