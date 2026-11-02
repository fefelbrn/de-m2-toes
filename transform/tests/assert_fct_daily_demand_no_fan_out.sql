-- Fails when the fact's totals differ from the order lines it sums: a join added or lost lines.
with fact as (
    select sum(units_sold) as units, sum(order_lines) as lines
    from {{ ref('fct_daily_demand') }}
),

source_lines as (
    select sum(qty) as units, count(*) as lines
    from {{ ref('int_order_lines') }}
)

select fact.units as fact_units, source_lines.units as line_units, fact.lines as fact_lines, source_lines.lines as line_count
from fact cross join source_lines
where fact.units != source_lines.units or fact.lines != source_lines.lines
