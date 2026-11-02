-- Step 4 · 2. The working set copied as native tables, untuned: the baseline every number is compared to.
-- Copied as they are (no cleaning, no deduplication): correctness is step 5.

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.orders` AS
SELECT * FROM `data-engineering-i2.toes_bronze.orders`;

-- order_items has no date of its own: it takes the order's. DISTINCT so an order Airbyte read twice does not double its lines.
CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.order_items` AS
SELECT i.*, o.order_date
FROM `data-engineering-i2.toes_bronze.order_items` AS i
JOIN (SELECT DISTINCT order_id, order_date FROM `data-engineering-i2.toes_bronze.orders`) AS o USING (order_id);

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.product` AS
SELECT * FROM `data-engineering-i2.toes_bronze.product`;

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.review` AS
SELECT * FROM `data-engineering-i2.toes_bronze.review`;

CREATE OR REPLACE TABLE `data-engineering-i2.toes_warehouse.product_reviews` AS
SELECT * FROM `data-engineering-i2.toes_bronze.product_reviews`;
