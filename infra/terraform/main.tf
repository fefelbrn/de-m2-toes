# Bronze landing bucket (L02). Lifecycle rules mirror ../lifecycle.json.
resource "google_storage_bucket" "bronze" {
  name                        = "data-engineering-i2-toes-futcn"
  labels                      = { layer = "bronze" }
  location                    = "EUROPE-WEST1"
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
    condition {
      age            = 30
      matches_prefix = ["bronze/"]
    }
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
    condition {
      age            = 90
      matches_prefix = ["bronze/"]
    }
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "ARCHIVE"
    }
    condition {
      age            = 365
      matches_prefix = ["bronze/"]
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

# One dataset per layer. Access entries are left out on purpose: Terraform
# keeps the current ones until step 10 manages them.
resource "google_bigquery_dataset" "bronze" {
  dataset_id                 = "toes_bronze"
  labels                     = { layer = "bronze" }
  location                   = "europe-west1"
  delete_contents_on_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_bigquery_dataset" "silver" {
  dataset_id                 = "toes_silver"
  labels                     = { layer = "silver" }
  location                   = "europe-west1"
  delete_contents_on_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_bigquery_dataset" "gold" {
  dataset_id                 = "toes_gold"
  labels                     = { layer = "gold" }
  location                   = "europe-west1"
  delete_contents_on_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_bigquery_dataset" "warehouse" {
  dataset_id                 = "toes_warehouse"
  labels                     = { layer = "warehouse" }
  location                   = "europe-west1"
  delete_contents_on_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}