SELECT COUNT(*) FROM dw.fact_transactions;          -- expect 1296675
SELECT nb_fraud FROM dw.mv_top_customers_fraud LIMIT 1;  -- expect 19