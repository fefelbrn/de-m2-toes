-- Step 7 · Bronze written by the scheduled extractor (ingestion/extract_day.py), read in place.
-- One file per shop day: bronze/extract_day/<table>/order_date=YYYY-MM-DD/<table>.parquet.
-- Run once, after the extractor has written at least one day (an external table needs a file to read).

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.extract_day_orders`
WITH PARTITION COLUMNS (order_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/extract_day/orders/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/extract_day/orders');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.extract_day_order_items`
WITH PARTITION COLUMNS (order_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/extract_day/order_items/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/extract_day/order_items');
