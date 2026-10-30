-- Q1 · Daily demand in August 2026, read straight from bronze (external tables).
-- order_items carries no date, so it takes the order's, as 02_native_baseline.sql does.
SELECT o.order_date, i.p_id, SUM(i.qty) AS units
FROM `data-engineering-i2.toes_bronze.order_items` AS i
JOIN (SELECT DISTINCT order_id, order_date FROM `data-engineering-i2.toes_bronze.orders`) AS o USING (order_id)
WHERE o.order_date BETWEEN '2026-08-01' AND '2026-08-31'
GROUP BY o.order_date, i.p_id;
