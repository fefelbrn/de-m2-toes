-- One row per day from the first to the last order, with the calendar attributes reports group by.
with days as (
    select day
    from unnest(generate_date_array(
        (select min(order_date) from {{ ref('int_order_lines') }}),
        (select max(order_date) from {{ ref('int_order_lines') }})
    )) as day
)

select
    day as date_day,
    extract(year from day) as year,
    extract(quarter from day) as quarter,
    extract(month from day) as month,
    format_date('%B', day) as month_name,
    extract(isoweek from day) as iso_week,
    format_date('%A', day) as day_name,
    extract(dayofweek from day) in (1, 7) as is_weekend
from days
