-- Q1 through the materialised view: same answer, read from mv_daily_demand.
SELECT order_date, p_id, units
FROM `data-engineering-i2.toes_warehouse.mv_daily_demand`
WHERE order_date BETWEEN '2026-08-01' AND '2026-08-31';
