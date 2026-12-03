\timing on

BEGIN;

INSERT INTO dw.fact_transactions
    (transaction_id, customer_key, merchant_key, date_key,
     transaction_at, amount, is_fraud, merchant_lat, merchant_lon)
SELECT 'TEST_' || g,
       (SELECT customer_key
        FROM dw.fact_transactions
        WHERE is_fraud
        GROUP BY customer_key
        ORDER BY COUNT(*) DESC, customer_key
        LIMIT 1),
       (SELECT MIN(merchant_key) FROM dw.dim_merchant),
       20200101,
       '2020-01-01 12:00:00',
       100.00,
       true,
       40.0,
       -75.0
FROM generate_series(1, 5) AS g;

SELECT 'BEFORE REFRESH' AS step;
SELECT * FROM dw.mv_top_customers_fraud;

REFRESH MATERIALIZED VIEW dw.mv_top_customers_fraud;

SELECT 'AFTER REFRESH' AS step;
SELECT * FROM dw.mv_top_customers_fraud;

ROLLBACK;

