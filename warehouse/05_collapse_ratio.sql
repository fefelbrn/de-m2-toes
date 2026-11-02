-- Step 4 · 5. Collapse ratio: order lines per stored row of each view. Near 1, the view saves nothing.
SELECT
  COUNT(*) AS order_lines,
  COUNT(DISTINCT FORMAT('%t|%s', order_date, p_id)) AS product_days,
  ROUND(COUNT(*) / COUNT(DISTINCT FORMAT('%t|%s', order_date, p_id)), 2) AS lines_per_daily_row,
  COUNT(DISTINCT FORMAT('%t|%s', DATE_TRUNC(order_date, MONTH), p_id)) AS product_months,
  ROUND(COUNT(*) / COUNT(DISTINCT FORMAT('%t|%s', DATE_TRUNC(order_date, MONTH), p_id)), 2) AS lines_per_monthly_row
FROM `data-engineering-i2.toes_warehouse.order_items_p`;
