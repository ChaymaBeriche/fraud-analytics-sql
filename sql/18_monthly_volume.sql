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
GROUP by d.day_name 

