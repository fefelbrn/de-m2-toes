-- Q2 · Revenue per product category, second quarter of 2026. Tables: native, untuned
SELECT p.category_id, ROUND(SUM(i.qty * i.price_at_purchase), 2) AS revenue
FROM `data-engineering-i2.toes_warehouse.order_items` AS i
JOIN `data-engineering-i2.toes_warehouse.product` AS p USING (p_id)
WHERE i.order_date BETWEEN '2026-04-01' AND '2026-06-30'
GROUP BY p.category_id
ORDER BY revenue DESC;
