-- Step 4 · 3. Tuned copies, measured against the baseline in docs/warehouse-tuning.md.
-- Monthly partitions: three years of orders make 37 of them; daily would make about 1,100 small ones (ADR-0002).

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.orders_p`
PARTITION BY DATE_TRUNC(order_date, MONTH)
CLUSTER BY buyer_id AS
SELECT * FROM `data-engineering-i2.toes_warehouse.orders`;

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.order_items_p`
PARTITION BY DATE_TRUNC(order_date, MONTH)
CLUSTER BY p_id AS
SELECT * FROM `data-engineering-i2.toes_warehouse.order_items`;

-- Small tables: clustering is tried to see whether it buys anything.
CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.product_c`
CLUSTER BY category_id AS
SELECT * FROM `data-engineering-i2.toes_warehouse.product`;

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.product_reviews_c`
CLUSTER BY p_id AS
SELECT * FROM `data-engineering-i2.toes_warehouse.product_reviews`;
