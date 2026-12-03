/* CREATE INDEX IF NOT EXISTS
idx_fact_customer_key
on dw.fact_transactions(customer_key);

ANALYZE dw.fact_transactions;

EXPLAIN ANALYZE
SELECT * FROM dw.fact_transactions WHERE customer_key = 1;


EXPLAIN ANALYZE
SELECT * FROM dw.fact_transactions WHERE customer_key < 900;

EXPLAIN ANALYZE
SELECT c.first_name , c.last_name, c.city,
        COUNT(*) FILTER (WHERE t.is_fraud) nb_fraud,
        SUM(t.amount) FILTER (WHERE t.is_fraud) sum_fraud
from dw.dim_customer c 
JOIN dw.fact_transactions t on c.customer_key = t.customer_key
GROUP by c.customer_key, c.first_name, c.last_name, c.city
ORDER by nb_fraud DESC
LIMIT 10;

CREATE INDEX IF NOT EXISTS
idx_fact_is_fraud
on dw.fact_transactions(is_fraud); 

DROP INDEX IF EXISTS dw.idx_fact_is_fraud;

CREATE INDEX IF NOT EXISTS idx_fact_fraud_only
    ON dw.fact_transactions (date_key)
    WHERE is_fraud;

EXPLAIN ANALYZE
    SELECT  d.year year_ ,
            d.month month_number,
            COUNT(*) fraud_number,
            SUM(t.amount) Amount
    from dw.fact_transactions t
    JOIN dw.dim_date d on d.date_key=t.date_key
    WHERE t.is_fraud
    GROUP BY  d.year, d.month
    ORDER BY  d.year, d.month ; */


