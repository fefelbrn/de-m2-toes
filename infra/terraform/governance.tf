# The sensitive classes of docs/governance.md as policy tags. A tagged column is refused to anyone without Fine-Grained Reader on its tag, whatever their role on the dataset. public and internal need no tag.

locals {
  # Class in docs/governance.md => policy tag name (no dots allowed in names).
  classes = {
    "pii.contact"   = "pii-contact"
    "pii.pseudonym" = "pii-pseudonym"
    "unclassified"  = "unclassified"
  }
}

resource "google_data_catalog_taxonomy" "classes" {
  region                 = "europe-west1"
  display_name           = "toes-data-classes"
  description            = "Team toes: the sensitive classes of docs/governance.md"
  activated_policy_types = ["FINE_GRAINED_ACCESS_CONTROL"]
}

resource "google_data_catalog_policy_tag" "class" {
  for_each = local.classes

  taxonomy     = google_data_catalog_taxonomy.classes.id
  display_name = each.value
  description  = "Class ${each.key} of docs/governance.md"
}

# Access matrix of docs/governance.md: engineers read every class. Analysts and the ML account get no grant here, so a tagged column is refused to them.
resource "google_data_catalog_policy_tag_iam_member" "engineers" {
  for_each = {
    for pair in setproduct(keys(local.classes), local.members) :
    "${pair[0]} ${pair[1]}" => { class = pair[0], member = pair[1] }
  }

  policy_tag = google_data_catalog_policy_tag.class[each.value.class].name
  role       = "roles/datacatalog.categoryFineGrainedReader"
  member     = each.value.member
}