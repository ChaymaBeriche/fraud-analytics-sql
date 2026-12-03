-- 15_function_fraud_rate.sql
-- PL/pgSQL function: fraud rate (in percent) of one customer.
-- Returns NULL, not an error, for a customer with no transactions.

CREATE OR REPLACE FUNCTION dw.customer_fraud_rate(p_customer_key integer)
RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
    v_rate numeric;
BEGIN
    -- NULLIF(COUNT(*), 0) turns a zero count into NULL, so we never divide by zero
    SELECT ROUND(COUNT(*) FILTER (WHERE is_fraud) * 100.0 / NULLIF(COUNT(*), 0), 2)
    INTO v_rate
    FROM dw.fact_transactions
    WHERE customer_key = p_customer_key;

    RETURN v_rate;
END;
$$;

-- Test 1: one customer
SELECT dw.customer_fraud_rate(1);

-- Test 2: the 3 customers with the most frauds
SELECT customer_key, dw.customer_fraud_rate(customer_key) AS fraud_rate
FROM dw.fact_transactions
WHERE is_fraud
GROUP BY customer_key
ORDER BY COUNT(*) DESC, customer_key
LIMIT 3;

-- Test 3: check a high rate by hand (a rate of 100 should mean total = frauds)
SELECT COUNT(*) AS total, COUNT(*) FILTER (WHERE is_fraud) AS frauds
FROM dw.fact_transactions
WHERE customer_key = 671;

-- Test 4: a customer that does not exist (expect NULL, not "division by zero")
SELECT dw.customer_fraud_rate(999999);
