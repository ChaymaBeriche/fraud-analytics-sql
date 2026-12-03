CREATE OR REPLACE FUNCTION dw.customer_fraud_rate(p_customer_key integer)
RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
    v_rate numeric;
BEGIN
    SELECT ROUND(COUNT(*) FILTER (WHERE is_fraud) * 100.0 / NULLIF(COUNT(*), 0), 2)
    INTO v_rate
    FROM dw.fact_transactions
    WHERE customer_key = p_customer_key;
     
    RETURN v_rate;
END;
$$;

SELECT dw.customer_fraud_rate(1);

SELECT customer_key, dw.customer_fraud_rate(customer_key) AS fraud_rate
FROM dw.fact_transactions
WHERE is_fraud
GROUP BY customer_key
ORDER BY COUNT(*) DESC, customer_key
LIMIT 3;

SELECT COUNT(*) AS total, COUNT(*) FILTER (WHERE is_fraud) AS frauds
FROM dw.fact_transactions
WHERE customer_key = 671;

SELECT dw.customer_fraud_rate(999999);