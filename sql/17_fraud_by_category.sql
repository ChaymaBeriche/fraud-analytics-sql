SELECT m.category,
       COUNT(*) AS total_transactions,
       COUNT(*) FILTER (WHERE t.is_fraud) AS nb_fraud,
       ROUND(100.0 * COUNT(*) FILTER (WHERE t.is_fraud) / COUNT(*), 2) AS fraud_rate_pct
FROM dw.fact_transactions t
JOIN dw.dim_merchant m ON m.merchant_key = t.merchant_key
GROUP BY m.category
ORDER BY fraud_rate_pct DESC;