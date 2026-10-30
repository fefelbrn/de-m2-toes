-- Step 4 · 4. Daily demand: units per product per day, the ML team's question.
-- Country joins in at silver (step 5), once addresses are cleaned.

CREATE MATERIALIZED VIEW IF NOT EXISTS `data-engineering-i2.toes_warehouse.mv_daily_demand`
CLUSTER BY order_date, p_id AS
SELECT order_date, p_id, SUM(qty) AS units, COUNT(*) AS order_lines
FROM `data-engineering-i2.toes_warehouse.order_items_p`
GROUP BY order_date, p_id;

-- Same at a coarser grain, to show how the collapse ratio moves.
CREATE MATERIALIZED VIEW IF NOT EXISTS `data-engineering-i2.toes_warehouse.mv_monthly_demand`
CLUSTER BY order_month, p_id AS
SELECT DATE_TRUNC(order_date, MONTH) AS order_month, p_id, SUM(qty) AS units, COUNT(*) AS order_lines
FROM `data-engineering-i2.toes_warehouse.order_items_p`
GROUP BY order_month, p_id;
