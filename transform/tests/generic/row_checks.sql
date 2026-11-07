{% test row_checks(model, not_null=[], unique=[]) %}
{#- One query per model instead of one per column and rule: BigQuery bills every
    query at least 10 MiB, so 53 single-column tests cost 530 MiB a build before
    reading a byte (step 9.2, docs/costs.md). Each failing row names its rule and
    column, so the diagnosis of the separate tests is kept. -#}
{%- set names = [] -%}
{%- set exprs = [] -%}
{%- for col in not_null -%}
    {%- do names.append('not_null__' ~ col) -%}
    {%- do exprs.append('countif(' ~ col ~ ' is null)') -%}
{%- endfor -%}
{%- for col in unique -%}
    {%- do names.append('unique__' ~ col) -%}
    {%- do exprs.append('count(' ~ col ~ ') - count(distinct ' ~ col ~ ')') -%}
{%- endfor -%}

with counts as (
    select
    {%- for i in range(names | length) %}
        {{ exprs[i] }} as {{ names[i] }}{{ "," if not loop.last }}
    {%- endfor %}
    from {{ model }}
)

select check_name, rows_failing
from counts
unpivot (rows_failing for check_name in ({{ names | join(', ') }}))
where rows_failing > 0
{% endtest %}