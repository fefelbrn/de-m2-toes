-- AC5: no day is missing: dim_date covers every day from the first to the last sale of the fact, gaps included.
with fact as (
    select min(order_date) as first_day, max(order_date) as last_day from {{ ref('fct_daily_demand') }}
),

calendar as (
    select min(date_day) as first_day, max(date_day) as last_day, count(*) as days from {{ ref('dim_date') }}
)

select fact.first_day, fact.last_day, calendar.first_day as calendar_first, calendar.last_day as calendar_last, calendar.days
from fact cross join calendar
where calendar.first_day != fact.first_day
   or calendar.last_day != fact.last_day
   or calendar.days != date_diff(fact.last_day, fact.first_day, day) + 1
