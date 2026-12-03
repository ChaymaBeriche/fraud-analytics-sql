-- Q1: fraud rate by hour of the day

SELECT EXTRACT(hour FROM transaction_at) AS hour_of_day,
       COUNT(*) FILTER (WHERE is_fraud) * 100.0 / COUNT(*) AS fraud_rate
FROM dw.fact_transactions
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- Q2: fraud rate on weekends vs weekdays

SELECT CASE WHEN d.is_weekend THEN 'weekends' ELSE 'weekdays' END AS day_type,
       COUNT(*) AS total_transaction,
       COUNT(*) FILTER (WHERE is_fraud) AS fraud_nb,
       ROUND(COUNT(*) FILTER (WHERE is_fraud) * 100.0 / COUNT(*), 2) AS fraud_rate
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
GROUP BY d.is_weekend;

-- Q3: total fraud by month
-- Note: June 2020 is incomplete (data ends on the 21st)

SELECT d.year AS year_,
       d.month AS month_number,
       COUNT(*) AS fraud_number,
       SUM(t.amount) AS amount
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
WHERE t.is_fraud
GROUP BY d.year, d.month
ORDER BY d.year, d.month;

-- Q4: age of fraud victims, fraud vs non-fraud

SELECT t.is_fraud,
       ROUND(AVG(EXTRACT(year FROM age(t.transaction_at, c.birth_date))), 1) AS avg_age
FROM dw.fact_transactions t
JOIN dw.dim_customer c ON c.customer_key = t.customer_key
GROUP BY t.is_fraud;

-- Q5: top 3 merchants per category by number of frauds

WITH merchant_table AS (
    SELECT m.category AS category,
           m.merchant_name AS merchant_name,
           COUNT(*) FILTER (WHERE t.is_fraud) AS nb_fraud
    FROM dw.dim_merchant m
    JOIN dw.fact_transactions t ON t.merchant_key = m.merchant_key
    GROUP BY m.category, m.merchant_name
),
ranked_items AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY category ORDER BY nb_fraud DESC) AS rn
    FROM merchant_table
)
SELECT *
FROM ranked_items
WHERE rn <= 3
ORDER BY category, rn;

-- Q6: customers with most frauds
-- customer_key breaks ties, so the top 10 is always the same

SELECT c.first_name, c.last_name, c.city,
       COUNT(*) FILTER (WHERE t.is_fraud) AS nb_fraud,
       SUM(t.amount) FILTER (WHERE t.is_fraud) AS sum_fraud
FROM dw.dim_customer c
JOIN dw.fact_transactions t ON c.customer_key = t.customer_key
GROUP BY c.customer_key, c.first_name, c.last_name, c.city
ORDER BY nb_fraud DESC, c.customer_key
LIMIT 10;

-- Q7: rolling 7-day fraud count (frauds in the last 7 days, for each day)

WITH daily AS (
    SELECT d.full_date,
           COUNT(t.transaction_id) FILTER (WHERE t.is_fraud) AS frauds
    FROM dw.dim_date d
    LEFT JOIN dw.fact_transactions t ON t.date_key = d.date_key
    GROUP BY d.full_date
)
SELECT full_date,
       frauds,
       SUM(frauds) OVER (
           ORDER BY full_date
           ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
       ) AS frauds_last_7_days
FROM daily
ORDER BY full_date;

-- Q8: fraud rate by state, compared with the national rate

WITH by_state AS (
    SELECT c.state,
           COUNT(*) AS total,
           COUNT(*) FILTER (WHERE t.is_fraud) AS frauds
    FROM dw.fact_transactions t
    JOIN dw.dim_customer c ON c.customer_key = t.customer_key
    GROUP BY c.state
)
SELECT state,
       total,
       frauds,
       ROUND(100.0 * frauds / total, 2) AS state_rate_pct,
       ROUND(100.0 * SUM(frauds) OVER () / SUM(total) OVER (), 2) AS national_rate_pct,
       ROUND(100.0 * frauds / total
             - 100.0 * SUM(frauds) OVER () / SUM(total) OVER (), 2) AS diff_in_points
FROM by_state
ORDER BY state_rate_pct DESC;

-- Q9: fraud rate by amount band

SELECT CASE
           WHEN amount < 50   THEN '1. under 50'
           WHEN amount < 200  THEN '2. 50 to 199'
           WHEN amount < 500  THEN '3. 200 to 499'
           WHEN amount < 1000 THEN '4. 500 to 999'
           ELSE                    '5. 1000 and more'
       END AS amount_band,
       COUNT(*) AS total,
       COUNT(*) FILTER (WHERE is_fraud) AS frauds,
       ROUND(100.0 * COUNT(*) FILTER (WHERE is_fraud) / COUNT(*), 2) AS fraud_rate_pct
FROM dw.fact_transactions
GROUP BY amount_band
ORDER BY amount_band;

-- Q10: change in fraud amount compared with the previous month
-- Note: June 2020 is incomplete (data ends on the 21st)

WITH monthly AS (
    SELECT d.year, d.month, SUM(t.amount) AS fraud_amount
    FROM dw.fact_transactions t
    JOIN dw.dim_date d ON d.date_key = t.date_key
    WHERE t.is_fraud
    GROUP BY d.year, d.month
),
with_previous AS (
    SELECT year, month, fraud_amount,
           LAG(fraud_amount) OVER (ORDER BY year, month) AS previous_amount
    FROM monthly
)
SELECT year, month, fraud_amount, previous_amount,
       ROUND(100.0 * (fraud_amount - previous_amount) / previous_amount, 1) AS change_pct
FROM with_previous
ORDER BY year, month;