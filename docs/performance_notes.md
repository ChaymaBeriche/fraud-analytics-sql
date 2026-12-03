# Performance notes

Conditions: Docker Desktop on Windows, PostgreSQL 17, 1,296,675 rows, warm cache, runs 2 and 3.

| Query | Method | Before | After | Cost |
|---|---|---|---|---|
| customer_key = 1 (2,065 rows) | btree index on customer_key | ~27 ms | ~2 ms | index 9 MB, slower inserts |
| Q3 fraud per month (7,506 rows) | full index on is_fraud | ~34 ms | ~8.5 ms | slower inserts |
| Q3 fraud per month | partial index (fraud only) | ~34 ms | ~8 ms | index 80 kB, almost no insert cost |
| Q6 top customers | materialized view | ~152 ms | ~0.04 ms | refresh ~110 ms, stale between refreshes |
| customer_key < 900 (92% of table) | index not used | ~150 ms | no change | Seq Scan is cheaper |