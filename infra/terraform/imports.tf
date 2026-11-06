# Resources created by hand in L02-L07, adopted into state without recreating them.

import {
  to = google_storage_bucket.bronze
  id = "data-engineering-i2-toes-futcn"
}

import {
  to = google_bigquery_dataset.bronze
  id = "projects/data-engineering-i2/datasets/toes_bronze"
}

import {
  to = google_bigquery_dataset.silver
  id = "projects/data-engineering-i2/datasets/toes_silver"
}

import {
  to = google_bigquery_dataset.gold
  id = "projects/data-engineering-i2/datasets/toes_gold"
}

import {
  to = google_bigquery_dataset.warehouse
  id = "projects/data-engineering-i2/datasets/toes_warehouse"
}