resource "google_storage_bucket" "snapshots" {
  project                     = var.project_id
  name                        = local.snapshot_bucket
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.bucket_force_destroy
  labels                      = local.labels

  lifecycle {
    precondition {
      condition     = length(local.snapshot_bucket) <= 56
      error_message = "The snapshot bucket's name is longer than 56 characters: set snapshot_bucket_name."
    }
  }

  depends_on = [google_project_service.apis]
}

resource "google_storage_bucket" "assets" {
  count = var.create_assets_bucket ? 1 : 0

  project                     = var.project_id
  name                        = "${local.snapshot_bucket}-assets"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.bucket_force_destroy
  labels                      = local.labels
}

resource "google_storage_bucket_iam_member" "snapshots" {
  for_each = {
    for pair in setproduct(
      ["substrate_gsa", "api_server_identity", "snapshot_transfer"],
      ["roles/storage.objectAdmin", "roles/storage.bucketViewer"],
    ) :
    "${pair[0]} ${pair[1]}" => { who = pair[0], role = pair[1] }
  }

  bucket = google_storage_bucket.snapshots.name
  role   = each.value.role
  member = {
    substrate_gsa       = "serviceAccount:${google_service_account.substrate.email}"
    api_server_identity = local.workload_principal["ate-api-server"]
    snapshot_transfer   = "serviceAccount:${google_service_account.snapshot_transfer.email}"
  }[each.value.who]
}

resource "google_storage_bucket_iam_member" "assets" {
  count = var.create_assets_bucket ? 1 : 0

  bucket = google_storage_bucket.assets[0].name
  role   = "roles/storage.objectViewer"
  member = local.workload_principal["atelet"]
}
