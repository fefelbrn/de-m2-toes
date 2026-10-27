# Ingestion

Arrives in **L03 · Batch, streaming, CDC**: the pipelines that bring Albert's
Marketplace's data into the bronze layer.

In **L06** each ingestion job gets its Dockerfile here.

| Folder | What |
|---|---|
| [`airbyte/`](airbyte/README.md) | Connection PostgreSQL → `bronze/postgres/` (issue 3.1) |
| [`batch/`](batch/) | One-off export of the CSV dump to `bronze/<table>/` (step 2) |
