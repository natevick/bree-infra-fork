data "google_compute_zones" "available" {
  project = var.project_id
  region  = var.region
  status  = "UP"

  depends_on = [google_project_service.apis]
}

locals {
  zones         = var.zones != null ? var.zones : slice(data.google_compute_zones.available.names, 0, 2)
  workload_pool = "${var.project_id}.svc.id.goog"

  labels = merge(var.labels, { "app" = "bree" })
}
