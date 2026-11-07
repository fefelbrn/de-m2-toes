# Warehouse

Step 4. BigQuery project `data-engineering-i2`, europe-west1, datasets `toes_bronze` (external) and `toes_warehouse` (native). Results and decisions: [docs/warehouse-tuning.md](../docs/warehouse-tuning.md).

Run in order, from the repository root:

```
bq query --project_id=data-engineering-i2 --location=europe-west1 --use_legacy_sql=false < warehouse/01_bronze_external.sql
```

`bq` reads the SQL from standard input: given as an argument, a file starting with `--` would be read as a flag.

| File | What |
|---|---|
| `01_bronze_external.sql` | The two datasets, and the Airbyte files and the clickstream as external tables |
| `02_native_baseline.sql` | The working set as native tables, untuned: the baseline |
| `03_tuned.sql` | `orders_p`, `order_items_p` by month; clustered copies |
| `04_mv_daily_demand.sql` | Materialised views, daily and monthly demand |
| `05_collapse_ratio.sql` | Order lines per row of each view |
| `queries/` | Q1 to Q3, untuned (`_before`) and tuned (`_after`); Q1 on bronze and through the view |
| `measure.sh` | Runs one file with the cache off and a cap (default 1 GiB); prints bytes processed, cost and time |


The four baseline tables made by `02_native_baseline.sql` (`orders`, `order_items`, `product`, `product_reviews`) were deleted on 2026-11-07 to save storage (step 9.2, [costs.md](../docs/costs.md)). Run `02` before `03` or any `queries/*_before.sql`: it recreates them.
