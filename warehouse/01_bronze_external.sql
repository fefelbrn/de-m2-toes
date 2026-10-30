-- Step 4 · 1. Datasets of the project, and bronze read in place as external tables.
-- Source: the Airbyte path, bronze/postgres/<table>/ingest_date=YYYY-MM-DD/ (ADR-0003).
-- customer and payment_details are left out: personal data, and no query here needs them.

CREATE SCHEMA IF NOT EXISTS `data-engineering-i2.toes_bronze` OPTIONS (location = 'europe-west1');
CREATE SCHEMA IF NOT EXISTS `data-engineering-i2.toes_warehouse` OPTIONS (location = 'europe-west1');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.orders`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/orders/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/orders');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.order_items`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/order_items/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/order_items');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.product`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/product/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/product');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.review`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/review/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/review');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.product_reviews`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/product_reviews/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/product_reviews');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.customer_shipping`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/customer_shipping/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/customer_shipping');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.shipping_details`
WITH PARTITION COLUMNS (ingest_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/postgres/shipping_details/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/postgres/shipping_details');

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i2.toes_bronze.clickstream`
WITH PARTITION COLUMNS (emitted_date DATE)
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i2-toes-futcn/bronze/clickstream/*'],
         hive_partition_uri_prefix = 'gs://data-engineering-i2-toes-futcn/bronze/clickstream');
