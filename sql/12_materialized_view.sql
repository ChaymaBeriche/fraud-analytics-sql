DROP MATERIALIZED VIEW IF EXISTS dw.mv_top_customers_fraud;
CREATE  MATERIALIZED VIEW IF NOT EXISTS dw.mv_top_customers_fraud AS
SELECT c.first_name , c.last_name, c.city,
        COUNT(*) FILTER (WHERE t.is_fraud) nb_fraud,
        SUM(t.amount) FILTER (WHERE t.is_fraud) sum_fraud
from dw.dim_customer c 
JOIN dw.fact_transactions t on c.customer_key = t.customer_key
GROUP by c.customer_key, c.first_name, c.last_name, c.city
ORDER by nb_fraud DESC, c.customer_key
LIMIT 10;

EXPLAIN ANALYZE
SELECT * FROM dw.mv_top_customers_fraud;

