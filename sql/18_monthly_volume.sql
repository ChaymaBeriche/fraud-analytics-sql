SELECT TO_CHAR(d.full_date, 'YYYY-MM') AS year_month,
       COUNT(t.transaction_id) AS nb_transactions,
       COUNT(DISTINCT d.full_date) AS nb_days,
       ROUND(COUNT(t.transaction_id)::numeric / COUNT(DISTINCT d.full_date), 1) AS transactions_per_day
FROM dw.dim_date d
LEFT JOIN dw.fact_transactions t ON t.date_key = d.date_key
GROUP BY TO_CHAR(d.full_date, 'YYYY-MM')
ORDER BY year_month;


SELECT d.full_date , COUNT(t.transaction_id) AS nb_transactions
FROM dw.dim_date d
LEFT JOIN dw.fact_transactions t ON t.date_key = d.date_key
where d.year = 2019 AND d.month = 12
GROUP BY d.full_date
ORDER BY nb_transactions DESC
limit 10; 


SELECT d.day_name ,
        COUNT(t.transaction_id) AS nb_transactions,
       COUNT(DISTINCT d.full_date) AS nb_days,
       ROUND(COUNT(t.transaction_id)::numeric / COUNT(DISTINCT d.full_date), 1) AS transactions_per_day 
from dw.dim_date d
JOIN dw.fact_transactions t ON t.date_key = d.date_key
GROUP BY d.day_name
ORDER BY transactions_per_day DESC;


SELECT TO_CHAR(d.full_date, 'YYYY-MM') AS year_month,
       COUNT(DISTINCT t.customer_key) AS active_customers,
       COUNT(*) AS nb_transactions,
       ROUND(COUNT(*)::numeric / COUNT(DISTINCT t.customer_key), 1) AS tx_per_customer
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
GROUP BY TO_CHAR(d.full_date, 'YYYY-MM')
ORDER BY year_month;

SELECT m.category,
       COUNT(*) FILTER (WHERE TO_CHAR(d.full_date, 'YYYY-MM') = '2019-11') AS nov_2019,
       COUNT(*) FILTER (WHERE TO_CHAR(d.full_date, 'YYYY-MM') = '2019-12') AS dec_2019,
       ROUND(
         COUNT(*) FILTER (WHERE TO_CHAR(d.full_date, 'YYYY-MM') = '2019-12')::numeric
         / COUNT(*) FILTER (WHERE TO_CHAR(d.full_date, 'YYYY-MM') = '2019-11'),
       2) AS ratio_dec_nov
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
JOIN dw.dim_merchant m ON m.merchant_key = t.merchant_key
WHERE TO_CHAR(d.full_date, 'YYYY-MM') IN ('2019-11', '2019-12')
GROUP BY m.category
ORDER BY ratio_dec_nov DESC;


SELECT TO_CHAR(d.full_date, 'YYYY-MM') AS year_month,
       COUNT(*) AS nb_transactions,
       COUNT(*) FILTER (WHERE t.is_fraud) AS nb_fraud,
       ROUND(100.0 * COUNT(*) FILTER (WHERE t.is_fraud) / COUNT(*), 2) AS fraud_rate_pct,
       ROUND(AVG(t.amount), 2) AS avg_amount
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
GROUP BY TO_CHAR(d.full_date, 'YYYY-MM')
ORDER BY year_month;