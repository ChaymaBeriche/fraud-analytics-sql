# Fraud Analytics in PostgreSQL

A small data warehouse for credit card fraud analysis, built with plain SQL in PostgreSQL 17 and Docker.

It is an **ELT pipeline**: the CSV is loaded as it is, then transformed inside the database into a star schema, queried, and tuned.

```
CSV  ->  raw  ->  staging  ->  star schema (dw)  ->  analytical queries  ->  performance tuning
```

**Dataset:** Kaggle [Credit Card Transactions Fraud Detection](https://www.kaggle.com/datasets/kartik2112/fraud-detection) (`fraudTrain.csv`): 1,296,675 simulated transactions from 1 Jan 2019 to 21 Jun 2020, of which 7,506 (0.58%) are fraud.

> This is a different dataset from the one used in my other project, [realtime-fraud-detection-spark](https://github.com/ChaymaBeriche/realtime-fraud-detection-spark), which uses the European `creditcard.csv`.

## Highlights

| What | Result |
|---|---|
| Star schema | 1 fact table (1,296,675 rows) and 3 dimensions, with primary and foreign keys |
| Analytical queries | 10 queries: window functions, `LAG`, rolling windows, `FILTER`, CTEs |
| Index on `customer_key` | one customer's transactions: **~27 ms to ~2 ms** |
| Partial index on fraud rows | Q3 about 4 times faster, with an index of only **80 kB** (the `customer_key` index is 9 MB) |
| Materialized view | top 10 fraud customers: **~152 ms to ~0.04 ms** |
| Extras | PL/pgSQL function, SCD type 2 demo, re-runnable SQL files, sanity checks |

## Data model

![ER diagram](docs/er_diagram.png)

The diagram source is in [`docs/er_diagram.mmd`](docs/er_diagram.mmd) (Mermaid).

| Table | Grain | Rows |
|---|---|---|
| `dw.fact_transactions` | one row per transaction | 1,296,675 |
| `dw.dim_customer` | one row per card | 983 |
| `dw.dim_merchant` | one row per merchant name and category | 700 |
| `dw.dim_date` | one row per day | 538 |

Design decisions, based on what the data showed (`04_quality_checks.sql` and `05_staging.sql`):

- No nulls and no duplicates in the key columns, and `trans_num` is unique, so it is the fact table's primary key.
- Every merchant name had a `fraud_` prefix, which staging removes.
- 7 merchants appear in 2 categories, so a merchant is identified by **name + category** (693 names, 700 pairs).
- Merchant GPS coordinates change from one transaction to the next, so they live in the fact table, not in the dimension.
- Each customer has exactly one city, job and street, so a plain dimension is enough. SCD type 2 is shown separately in a demo.
- `dim_date` uses a readable key (`YYYYMMDD`) and `is_weekend` is computed once, from the ISO day of week.
- After loading, staging and fact tables match on row count, fraud count and total amount (checked again by `14_check.sql`).

## How to run it

Requirements: Docker Desktop, and `fraudTrain.csv` from Kaggle placed in `data/` (the CSV is not in Git).

Start PostgreSQL:

```powershell
docker compose up -d
```

Run every SQL file in order. Each file is re-runnable, so you can run the loop again at any time:

```powershell
Get-ChildItem sql\*.sql | Sort-Object Name | ForEach-Object {
    Write-Host "Running $($_.Name)"
    docker compose exec -T db psql -v ON_ERROR_STOP=1 -P pager=off -U chayma -d fraud -f "/sql/$($_.Name)"
}
```

Or run one file:

```powershell
docker compose exec db psql -P pager=off -U chayma -d fraud -f /sql/10_analytics.sql
```

Open an interactive session:

```powershell
docker compose exec db psql -U chayma -d fraud
```

Connection details for a BI tool such as Power BI: host `localhost`, port `5432`, database `fraud`, user `chayma`. The password in `docker-compose.yml` is for local use only.

## Pipeline steps

| File | What it does |
|---|---|
| `01_raw_schema.sql`, `02_raw_table.sql` | Create schema `raw` and `raw.transactions`, with the same columns as the CSV |
| `03_load_raw.sql` | `TRUNCATE` and `COPY` of the CSV |
| `04_quality_checks.sql` | Health checks: nulls, duplicates, odd values, distinct counts |
| `05_staging.sql` | Clean copy in `staging.transactions`: renamed columns, boolean `is_fraud`, no `fraud_` prefix |
| `06_dim_customer.sql`, `07_dim_merchant.sql`, `08_dim_date.sql` | The three dimensions, with surrogate keys |
| `09_fact_transactions.sql` | Fact table with foreign keys, plus a staging vs fact reconciliation |
| `10_analytics.sql` | Analytical queries Q1 to Q10 |
| `11_performance.sql` | Index experiments, measured with `EXPLAIN ANALYZE` |
| `12_materialized_view.sql` | Materialized view for Q6 |
| `13_mv_refresh_test.sql` | Proof that a materialized view is stale until refreshed (runs inside a rolled-back transaction) |
| `14_check.sql` | Sanity checks: staging vs fact, no leftover test rows, view is up to date |
| `15_function_fraud_rate.sql` | PL/pgSQL function `dw.customer_fraud_rate` |
| `16_scd2_demo.sql` | Slowly Changing Dimension type 2 demo |
| `17_fraud_by_category.sql` | Fraud count and rate by merchant category |
| `18_monthly_volume.sql` | Volume by month, by weekday, December 2019 investigation, fraud rate by month |

Files `06` to `09` use `DROP TABLE ... CASCADE`, so the whole pipeline can be rebuilt on an existing database. The materialized view depends on these tables and is rebuilt by `12`.

## Analytical queries (`10_analytics.sql`)

| Query | Question | Techniques |
|---|---|---|
| Q1 | Fraud rate by hour of the day | `EXTRACT`, `FILTER` |
| Q2 | Fraud rate on weekends vs weekdays | join to `dim_date`, `CASE` |
| Q3 | Fraud count and amount by month | join, aggregation |
| Q4 | Average age of customers, fraud vs non-fraud | `age()` |
| Q5 | Top 3 merchants per category by fraud count | CTE, `ROW_NUMBER` |
| Q6 | Top 10 customers by fraud count | aggregation, tie-breaker in `ORDER BY` |
| Q7 | Rolling 7-day fraud count | `LEFT JOIN` to keep empty days, window frame |
| Q8 | Fraud rate by state compared with the national rate | window `SUM() OVER ()` |
| Q9 | Fraud rate by amount band | `CASE` bands |
| Q10 | Month-over-month change in fraud amount | `LAG` |

## Performance tuning

Everything is in `11_performance.sql`, `12_materialized_view.sql` and [`docs/performance_notes.md`](docs/performance_notes.md).

**Method:** run `EXPLAIN ANALYZE` before the change, change one thing, run `ANALYZE` to refresh the planner statistics, measure again. Each test is run 3 times and the warm runs are compared.

Conditions: Docker Desktop on Windows, PostgreSQL 17, 1,296,675 rows, warm cache. Times are approximate and vary a little from run to run.

| Query | Method | Before | After | Cost |
|---|---|---|---|---|
| `customer_key = 1` (2,065 rows, 0.16%) | B-tree index on `customer_key` | ~27 ms, Parallel Seq Scan | ~2 ms, Bitmap Index Scan | 9 MB index, slower inserts |
| Q3 fraud per month (7,506 rows, 0.58%) | Full index on `is_fraud` | ~34 ms, Parallel Seq Scan | ~8.5 ms, Index Scan | slower inserts |
| Q3 fraud per month | Partial index `WHERE is_fraud` | ~34 ms | ~8 ms, Index Scan | **80 kB** index, almost no insert cost |
| Q6 top customers | Materialized view | ~152 ms | ~0.04 ms | refresh takes ~110 ms, data is stale between refreshes |
| `customer_key < 900` (92% of the table) | index exists but is ignored | ~150 ms | no change | Seq Scan is cheaper |

Index sizes on `fact_transactions`: primary key 94 MB, `customer_key` index 9 MB, partial fraud index 80 kB.

What I learned:

- **A foreign key does not create an index in PostgreSQL.** A primary key or a unique constraint does. The three foreign keys of the fact table had no index until I added one.
- **An index helps when a query reads a small part of the table.** For 92% of the table the planner correctly ignores it, and the estimate (1,196,407 rows) was almost exactly the real count (1,196,589) thanks to `ANALYZE`.
- **Q6 reads every row by design,** so no index can help. A materialized view stores the result instead.
- **A partial index gives the same speed as a full index on `is_fraud`** (~8 ms vs ~8.5 ms), but it only holds the 7,506 fraud rows (80 kB), and normal (non-fraud) inserts do not touch it.
- **Always compare warm runs.** My first baseline (~140 ms) was measured on a cold cache. The same query ran in ~27 ms once the data was in memory, so using the cold number would have credited the index with the work of the cache.
- **Every index has a cost:** disk space and slower writes. This warehouse is loaded in batches and mostly read, so the trade is worth it. A live card system with thousands of inserts per second would index much more carefully.

## Advanced features

**Materialized view** `dw.mv_top_customers_fraud`: the result of Q6, with `customer_key` as a tie-breaker so the top 10 is stable. It is a snapshot, and `13_mv_refresh_test.sql` proves it inside a transaction that is rolled back. It inserts 5 fake fraud rows for the top customer:

| | `nb_fraud` | `sum_fraud` |
|---|---|---|
| Before `REFRESH` | 19 | 12,011.59 |
| After `REFRESH` | 24 | 12,511.59 |

**PL/pgSQL function** `dw.customer_fraud_rate(customer_key)`: returns the fraud rate of a customer in percent. It uses `NULLIF` and returns `NULL`, not a "division by zero" error, for a customer with no transactions.

```sql
SELECT dw.customer_fraud_rate(255);     -- 1.92
SELECT dw.customer_fraud_rate(999999);  -- NULL
```

**SCD type 2 demo** `dw.dim_customer_scd2`: keeps the history of a customer who moves, with `valid_from`, `valid_to` and `is_current`. A change closes the old row and adds a new one, so the question "where did the customer live on this date?" has an answer. It runs on a separate demo table, because the dataset itself has no history.

## Repository structure

```
fraud-analytics-sql/
├── docker-compose.yml        PostgreSQL 17, with ./data and ./sql mounted in the container
├── data/                     fraudTrain.csv (not in Git)
├── sql/                      01 to 16, run in order
└── docs/
    ├── er_diagram.png        star schema diagram
    ├── er_diagram.mmd        diagram source (Mermaid)
    └── performance_notes.md  before and after numbers
```

## Findings

All figures come from the queries in `17_fraud_by_category.sql` and `18_monthly_volume.sql`. The data is simulated, so these describe the dataset, not real cardholders.

**Fraud by category.** `shopping_net` (1.76%), `misc_net` (1.45%) and `grocery_pos` (1.41%) have the highest fraud rates, against 0.58% overall.

**Weekly cycle.** Monday (3,346 transactions per day) and Sunday (3,254) are the busiest days, about twice Wednesday (1,702).

**December 2019 spike.** December has 4,550 transactions per day, against 2,347 in November and 1,684 in January. Drilling down:

- It is spread over the whole month, not a few days. The ten busiest days are all Sundays and Mondays.
- The same customers (about 910 active per month) made about twice as many transactions: 154 per customer in December, 73 to 96 in other months.
- Every one of the 14 categories grew by 1.95x to 2.07x.
- The average amount stays flat at about 70.

A uniform 2x across customers and categories does not look like real holiday shopping. It most likely comes from the data generator. The cause cannot be proven from the data alone.

**Fraud rate follows volume, not risk.** Monthly fraud counts stay in a narrow band (302 to 592) while volume ranges from 47,791 to 141,060 transactions. So the rate is highest in quiet months (about 1.0% in Jan and Feb 2019) and lowest in busy ones (0.38% in July 2019, 0.42% in December 2019). Comparing monthly fraud rates alone would be misleading.

## Limitations

- June 2020 is incomplete: the data ends on the 21st, so its monthly figures (Q3, Q10) cover only 21 days and should not be compared directly with a full month.
- The data is simulated, so the fraud patterns are not real-world patterns.
- Performance numbers come from one laptop running Docker Desktop. They are good for comparing methods, not as absolute values.
- The materialized view is refreshed by hand: it is stale between refreshes.
- The SCD type 2 table is a demo and is not linked to the fact table.

## Next steps

- Connect Power BI to this database and build a fraud dashboard.
- Schedule the pipeline and the materialized view refresh with Airflow.
- Rebuild the transformations with dbt.
- Try `REFRESH MATERIALIZED VIEW CONCURRENTLY`, which needs a unique index on the view.
