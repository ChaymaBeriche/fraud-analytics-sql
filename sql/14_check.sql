-- 14_check.sql
-- Sanity checks on the finished warehouse. Run it after 13_mv_refresh_test.sql:
-- the ROLLBACK there must leave no trace. Every "ok" column must say OK.

-- 1. Staging and fact table agree on rows, fraud count and total amount
SELECT s.rows_ AS staging_rows, f.rows_ AS fact_rows,
       s.frauds AS staging_frauds, f.frauds AS fact_frauds,
       s.total AS staging_total, f.total AS fact_total,
       CASE WHEN s.rows_ = f.rows_ AND s.frauds = f.frauds AND s.total = f.total
            THEN 'OK' ELSE 'MISMATCH' END AS ok
FROM (SELECT COUNT(*) AS rows_, COUNT(*) FILTER (WHERE is_fraud) AS frauds, SUM(amount) AS total
      FROM staging.transactions) s,
     (SELECT COUNT(*) AS rows_, COUNT(*) FILTER (WHERE is_fraud) AS frauds, SUM(amount) AS total
      FROM dw.fact_transactions) f;

-- 2. The test rows of 13_mv_refresh_test.sql were rolled back
SELECT COUNT(*) AS leftover_test_rows,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'MISMATCH' END AS ok
FROM dw.fact_transactions
WHERE transaction_id LIKE 'TEST\_%';

-- 3. The materialized view is up to date: its best customer matches the live data
SELECT (SELECT MAX(nb_fraud) FROM dw.mv_top_customers_fraud) AS mv_top_nb_fraud,
       (SELECT MAX(n) FROM (SELECT COUNT(*) AS n
                            FROM dw.fact_transactions
                            WHERE is_fraud
                            GROUP BY customer_key) x) AS live_top_nb_fraud;
