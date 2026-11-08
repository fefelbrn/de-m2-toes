-- One row per country of any shipping address (the fact uses default ones only, a subset), plus Unknown for buyers without one.
select distinct country
from {{ ref('stg_shipping_details') }}
union distinct
select 'Unknown'
