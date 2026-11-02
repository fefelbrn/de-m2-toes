-- AC3: gold holds no personal data: lists every gold column named like an identifier, a contact or a secret.
{% set gold = ref('fct_daily_demand') %}
select table_name, column_name
from `{{ gold.database }}`.`{{ gold.schema }}`.INFORMATION_SCHEMA.COLUMNS
where lower(column_name) in (
    'buyer_id', 'c_id', 'session_id', 'address_id', 'payment_id',
    'fname', 'lname', 'email', 'phone', 'street_address', 'city', 'zip', 'billing_address',
    'pwd', 'card_no', 'cvv', 'expiry_date', 'review_text', 'title'
)
