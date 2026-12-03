-- 12_materialized_view.sql
-- Q6 (top 10 customers by fraud count) reads the whole fact table, so an index cannot help.
-- A materialized view stores the RESULT instead: reading it costs almost nothing.
--
-- It is a snapshot. It does not change when new transactions arrive.
-- To update it:  REFRESH MATERIALIZED VIEW dw.mv_top_customers_fraud;
-- (see 13_mv_refresh_test.sql for a proof)

-- Drop first, so the file is re-runnable and always rebuilds the latest definition
DROP MATERIALIZED VIEW IF EXISTS dw.mv_top_customers_fraud;

CREATE MATERIALIZED VIEW dw.mv_top_customers_fraud AS
SELECT c.first_name, c.last_name, c.city,
       COUNT(*) FILTER (WHERE t.is_fraud) AS nb_fraud,
       SUM(t.amount) FILTER (WHERE t.is_fraud) AS sum_fraud
FROM dw.dim_customer c
JOIN dw.fact_transactions t ON c.customer_key = t.customer_key
GROUP BY c.customer_key, c.first_name, c.last_name, c.city
-- customer_key breaks ties, so the top 10 is always the same
ORDER BY nb_fraud DESC, c.customer_key
LIMIT 10;

-- A new materialized view has no statistics yet: collect them so the plan estimate is right
ANALYZE dw.mv_top_customers_fraud;

-- Measure: expect a Seq Scan on 10 rows, well under 1 ms
EXPLAIN ANALYZE
SELECT * FROM dw.mv_top_customers_fraud;
