-- 16_scd2_demo.sql
-- Slowly Changing Dimension, type 2 (SCD2): keep the HISTORY of a customer who changes.
-- Built on a separate demo table, because the real dataset has no history
-- (each customer has exactly one city). The real star schema is not touched.
--
-- Idea: a change never overwrites the old row. We close it, and add a new row.

DROP TABLE IF EXISTS dw.dim_customer_scd2;

CREATE TABLE dw.dim_customer_scd2 (
    customer_key  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,  -- one key per VERSION
    card_number   text NOT NULL,   -- business key: NOT unique, the same person has several versions
    first_name    text,
    city          text,
    valid_from    date NOT NULL,
    valid_to      date,            -- NULL = still valid
    is_current    boolean NOT NULL
);

-- Version 1: Anna lives in Austin since 2019
INSERT INTO dw.dim_customer_scd2 (card_number, first_name, city, valid_from, valid_to, is_current)
VALUES ('1111', 'Anna', 'Austin', '2019-01-01', NULL, true);

SELECT * FROM dw.dim_customer_scd2;

-- On 2020-03-01 Anna moves to Columbus. Two actions, always together:
-- Action 1: close the old row
UPDATE dw.dim_customer_scd2
SET valid_to = '2020-03-01', is_current = false
WHERE card_number = '1111' AND is_current;

SELECT * FROM dw.dim_customer_scd2;

-- Action 2: add the new version
INSERT INTO dw.dim_customer_scd2 (card_number, first_name, city, valid_from, valid_to, is_current)
VALUES ('1111', 'Anna', 'Columbus', '2020-03-01', NULL, true);

SELECT * FROM dw.dim_customer_scd2 ORDER BY customer_key;

-- Time travel: where did Anna live on a given date? (expect Austin)
-- valid_from <= date < valid_to, so the move date belongs only to the new row
SELECT city
FROM dw.dim_customer_scd2
WHERE card_number = '1111'
  AND valid_from <= '2019-06-15'
  AND '2019-06-15' < COALESCE(valid_to, '9999-12-31');

-- Same question, one year later (expect Columbus)
SELECT city
FROM dw.dim_customer_scd2
WHERE card_number = '1111'
  AND valid_from <= '2020-06-15'
  AND '2020-06-15' < COALESCE(valid_to, '9999-12-31');
