-- Fails on every (day, product, country) found more than once in the fact.
select order_date, p_id, country, count(*) as rows_found
from {{ ref('fct_daily_demand') }}
group by order_date, p_id, country
having count(*) > 1
