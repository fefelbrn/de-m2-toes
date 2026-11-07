# Resource-level access for the five of us. The pipeline runs under our own accounts (no service account can be created), so these are its grants. Project-level bindings are out of reach by design (step 10).

locals {
  members = toset([
    "user:cbonneviale@albertschool.com",
    "user:fluberne@albertschool.com",
    "user:ngilhodes@albertschool.com",
    "user:talaphilippe@albertschool.com",
    "user:uzanchi@albertschool.com",
  ])

  datasets = {
    bronze    = google_bigquery_dataset.bronze.dataset_id
    silver    = google_bigquery_dataset.silver.dataset_id
    gold      = google_bigquery_dataset.gold.dataset_id
    warehouse = google_bigquery_dataset.warehouse.dataset_id
  }

  dataset_grants = {
    for pair in setproduct(keys(local.datasets), local.members) :
    "${pair[0]} ${pair[1]}" => { dataset = local.datasets[pair[0]], member = pair[1] }
  }
}

# Land and replay loads in bronze.
resource "google_storage_bucket_iam_member" "bronze_members" {
  for_each = local.members

  bucket = google_storage_bucket.bronze.name
  role   = "roles/storage.objectAdmin"
  member = each.value
}

# Load bronze tables, build silver and gold with dbt. toes_warehouse is read-only:
# step 4 is over and nothing in the pipeline writes it (narrowed in step 10.2).
resource "google_bigquery_dataset_iam_member" "members" {
  for_each = local.dataset_grants

  dataset_id = each.value.dataset
  role       = each.value.dataset == google_bigquery_dataset.warehouse.dataset_id ? "roles/bigquery.dataViewer" : "roles/bigquery.dataEditor"
  member     = each.value.member
}
