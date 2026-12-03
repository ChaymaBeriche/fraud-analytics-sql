-- 11_performance.sql
-- Index experiments, measured with EXPLAIN ANALYZE.
--
-- How to use this file:
--   1. Run it twice and read the SECOND run (warm cache).
--   2. Compare the "Execution Time" of each "before" and "after" plan.
--   3. Each block starts with a SELECT that prints its own label, so the output is easy to read.
--
-- NOTE: EXPLAIN ANALYZE really executes the query. It is safe here because we only read data.
--
-- Final state after this file: idx_fact_customer_key and idx_fact_fraud_only exist.

-- Start from a known state: none of the experiment indexes exist
DROP INDEX IF EXISTS dw.idx_fact_customer_key;
DROP INDEX IF EXISTS dw.idx_fact_is_fraud;
DROP INDEX IF EXISTS dw.idx_fact_fraud_only;
ANALYZE dw.fact_transactions;


-- ============================================================
-- Experiment 1: index on customer_key
-- A foreign key does NOT create an index in PostgreSQL.
-- ============================================================

SELECT '1a. customer_key = 1, NO index (expect: Parallel Seq Scan)' AS step;
EXPLAIN ANALYZE
SELECT * FROM dw.fact_transactions WHERE customer_key = 1;

CREATE INDEX idx_fact_customer_key
    ON dw.fact_transactions (customer_key);

-- Refresh the planner statistics, so it knows about the new index
ANALYZE dw.fact_transactions;

SELECT '1b. customer_key = 1, WITH index (expect: Bitmap Index Scan)' AS step;
EXPLAIN ANALYZE
SELECT * FROM dw.fact_transactions WHERE customer_key = 1;

-- A query that needs most of the table: the planner should ignore the index
SELECT '1c. customer_key < 900 = 92% of the table (expect: Seq Scan, index ignored)' AS step;
EXPLAIN ANALYZE
SELECT * FROM dw.fact_transactions WHERE customer_key < 900;

-- Q6 reads every row (it counts frauds for every customer): no index can help.
-- This is why Q6 gets a materialized view instead (see 12_materialized_view.sql).
SELECT '1d. Q6 top 10 customers, reads 100% of the table (expect: Parallel Seq Scan)' AS step;
EXPLAIN ANALYZE
SELECT c.first_name, c.last_name, c.city,
       COUNT(*) FILTER (WHERE t.is_fraud) AS nb_fraud,
       SUM(t.amount) FILTER (WHERE t.is_fraud) AS sum_fraud
FROM dw.dim_customer c
JOIN dw.fact_transactions t ON c.customer_key = t.customer_key
GROUP BY c.customer_key, c.first_name, c.last_name, c.city
ORDER BY nb_fraud DESC, c.customer_key
LIMIT 10;


-- ============================================================
-- Experiment 2: Q3 (fraud per month) reads only about 0.58% of the table
-- ============================================================

SELECT '2a. Q3, NO index on is_fraud (expect: Parallel Seq Scan)' AS step;
EXPLAIN ANALYZE
SELECT d.year AS year_,
       d.month AS month_number,
       COUNT(*) AS fraud_number,
       SUM(t.amount) AS amount
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
WHERE t.is_fraud
GROUP BY d.year, d.month
ORDER BY d.year, d.month;

-- 2b: a full index on is_fraud (every row is in the index)
CREATE INDEX idx_fact_is_fraud
    ON dw.fact_transactions (is_fraud);
ANALYZE dw.fact_transactions;

SELECT '2b. Q3, FULL index on is_fraud (expect: Index Scan)' AS step;
EXPLAIN ANALYZE
SELECT d.year AS year_,
       d.month AS month_number,
       COUNT(*) AS fraud_number,
       SUM(t.amount) AS amount
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
WHERE t.is_fraud
GROUP BY d.year, d.month
ORDER BY d.year, d.month;

-- 2c: a partial index keeps only the fraud rows, so it is tiny
-- and normal (non-fraud) inserts do not touch it.
-- We drop the full index first, so the planner can only choose the partial one.
DROP INDEX dw.idx_fact_is_fraud;

CREATE INDEX idx_fact_fraud_only
    ON dw.fact_transactions (date_key)
    WHERE is_fraud;
ANALYZE dw.fact_transactions;

SELECT '2c. Q3, PARTIAL index WHERE is_fraud (expect: an index scan, same speed as 2b, much smaller index)' AS step;
EXPLAIN ANALYZE
SELECT d.year AS year_,
       d.month AS month_number,
       COUNT(*) AS fraud_number,
       SUM(t.amount) AS amount
FROM dw.fact_transactions t
JOIN dw.dim_date d ON d.date_key = t.date_key
WHERE t.is_fraud
GROUP BY d.year, d.month
ORDER BY d.year, d.month;


-- ============================================================
-- Index sizes: the cost of each notebook in disk space
-- ============================================================

SELECT '3. Index sizes on dw.fact_transactions' AS step;
SELECT indexname,
       pg_size_pretty(pg_relation_size(('dw.' || indexname)::regclass)) AS size
FROM pg_indexes
WHERE schemaname = 'dw'
  AND tablename = 'fact_transactions'
ORDER BY indexname;
