-- AC6: the country is known for almost every sale: fails when over 1% of order lines are Unknown.
select countif(country = 'Unknown') as unknown_lines, count(*) as lines
from {{ ref('int_order_lines') }}
having countif(country = 'Unknown') > 0.01 * count(*)
