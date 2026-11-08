-- One row per product with its category name; stock is left out, it changes with every order.
select
    products.p_id,
    products.p_name,
    products.category_id,
    categories.category_name,
    products.price as list_price
from {{ ref('stg_product') }} as products
left join {{ ref('categories') }} as categories using (category_id)
