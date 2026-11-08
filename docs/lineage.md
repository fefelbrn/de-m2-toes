# Lineage: from bronze to the daily-demand star

Issue 5.3 (#53). Which table is built from which, as dbt sees it on 2026-11-02. The live graph: `cd transform && dbt docs generate --profiles-dir . && dbt docs serve --profiles-dir .`, then the button at the bottom right of any page.

![dbt docs lineage graph, every node selected](model/img/lineage-dbt-docs.png)

The same graph, readable on GitHub:

```mermaid
flowchart LR
  subgraph bronze["toes_bronze (external tables on GCS)"]
    b_orders[orders]
    b_items[order_items]
    b_product[product]
    b_cs[customer_shipping]
    b_sd[shipping_details]
    b_review[review]
    b_pr[product_reviews]
    b_click[clickstream]
  end
  subgraph silver["toes_silver"]
    stg_orders
    stg_order_items
    stg_product
    stg_customer_shipping
    stg_shipping_details
    stg_review
    stg_product_reviews
    stg_clickstream
    categories[(categories seed)]
    int_order_lines
  end
  subgraph gold["toes_gold"]
    fct_daily_demand
    dim_product
    dim_country
    dim_date
  end
  b_orders --> stg_orders
  b_items --> stg_order_items
  b_product --> stg_product
  b_cs --> stg_customer_shipping
  b_sd --> stg_shipping_details
  b_review --> stg_review
  b_pr --> stg_product_reviews
  b_click --> stg_clickstream
  stg_orders --> int_order_lines
  stg_order_items --> int_order_lines
  stg_customer_shipping --> int_order_lines
  stg_shipping_details --> int_order_lines
  int_order_lines --> fct_daily_demand
  int_order_lines --> dim_date
  stg_product --> dim_product
  categories --> dim_product
  stg_shipping_details --> dim_country
```

## What the graph shows

- **One path into gold.** Every number of `fct_daily_demand` goes through `int_order_lines`, where the copied orders are removed and the country is joined. A fix to either rule is made once, there.
- **Three silver views lead nowhere yet.** `stg_review`, `stg_product_reviews` and `stg_clickstream` feed no gold table: the daily-demand star does not need them. `stg_clickstream` is read by acceptance test AC4 (the shop and the database agree), not by a model. They are kept for the next questions (ratings per product, funnel from view to order).
- **`categories` is the only input that is not bronze:** a seed, because Airbyte does not sync `category`.
- **Tests hang off the end.** The grain and fan-out tests and the seven acceptance tests ([acceptance-criteria.md](acceptance-criteria.md)) read gold and silver; nothing reads them.
