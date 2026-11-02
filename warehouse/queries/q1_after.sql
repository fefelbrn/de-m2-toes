-- Q1 · Daily demand in August 2026: units per product per day (the ML team's input). Table: partitioned by month, clustered by p_id
SELECT order_date, p_id, SUM(qty) AS units
FROM `data-engineering-i2.toes_warehouse.order_items_p`
WHERE order_date BETWEEN '2026-08-01' AND '2026-08-31'
GROUP BY order_date, p_id;
