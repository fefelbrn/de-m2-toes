-- Q3 · Rating of one product: how many reviews, average stars. Tables: native, untuned
SELECT pr.p_id, COUNT(*) AS reviews, ROUND(AVG(r.rating), 2) AS avg_rating
FROM `data-engineering-i2.toes_warehouse.product_reviews` AS pr
JOIN `data-engineering-i2.toes_warehouse.review` AS r USING (review_id)
WHERE pr.p_id = 'B01F97QDW2'
GROUP BY pr.p_id;
