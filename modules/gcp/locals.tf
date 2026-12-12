data "google_project" "this" {
  project_id = var.project_id
}

data "google_compute_zones" "available" {
  project = var.project_id
  region  = var.region
  status  = "UP"

  depends_on = [google_project_service.apis]
}

locals {
  zones         = var.zones != null ? var.zones : slice(data.google_compute_zones.available.names, 0, 2)
  workload_pool = "${var.project_id}.svc.id.goog"
  cluster_pool  = google_container_cluster.main.workload_identity_config[0].workload_pool

  snapshot_bucket = coalesce(var.snapshot_bucket_name, "${var.project_id}-${var.name}-snapshots")

  bree_namespace      = "bree-system"
  substrate_namespace = "ate-system"

  labels = merge(var.labels, { "app" = "bree" })

  workload_principal = {
    for ksa in ["atelet", "ate-api-server"] :
    ksa => "principal://iam.googleapis.com/projects/${data.google_project.this.number}/locations/global/workloadIdentityPools/${local.cluster_pool}/subject/ns/${local.substrate_namespace}/sa/${ksa}"
  }

  database_users = {
    bree      = trimsuffix(google_service_account.bree_db.email, ".gserviceaccount.com")
    substrate = trimsuffix(google_service_account.substrate.email, ".gserviceaccount.com")
  }
}
