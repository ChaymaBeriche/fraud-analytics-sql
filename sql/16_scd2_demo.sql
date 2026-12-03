DROP TABLE IF EXISTS dw.dim_customer_scd2;

CREATE TABLE dw.dim_customer_scd2 (
    customer_key  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    card_number   text NOT NULL,
    first_name    text,
    city          text,
    valid_from    date NOT NULL,
    valid_to      date,
    is_current    boolean NOT NULL
);

INSERT INTO dw.dim_customer_scd2 (card_number, first_name, city, valid_from, valid_to, is_current)
VALUES ('1111', 'Anna', 'Austin', '2019-01-01', NULL, true);

SELECT * FROM dw.dim_customer_scd2;

UPDATE dw.dim_customer_scd2 
set valid_to = '2020-03-01' ,is_current = false
WHERE card_number = '1111' AND is_current;

SELECT * FROM dw.dim_customer_scd2;

INSERT INTO dw.dim_customer_scd2 (card_number, first_name, city, valid_from, valid_to, is_current)
VALUES ('1111', 'Anna', 'Columbus', '2020-03-01', NULL, true);

SELECT * FROM dw.dim_customer_scd2 ORDER BY customer_key;

SELECT city
FROM dw.dim_customer_scd2
WHERE card_number = '1111'
  AND valid_from <= '2019-06-15'
  AND '2019-06-15' < COALESCE(valid_to, '9999-12-31');

SELECT city
FROM dw.dim_customer_scd2
WHERE card_number = '1111'
  AND valid_from <= '2020-06-15'
  AND '2020-06-15' < COALESCE(valid_to, '9999-12-31');