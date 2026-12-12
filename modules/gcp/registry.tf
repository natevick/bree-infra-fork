resource "google_artifact_registry_repository" "environments" {
  project       = var.project_id
  location      = var.region
  repository_id = "${var.name}-environments"
  format        = "DOCKER"
  description   = "Bree's environment images: the builder pushes, Substrate's atelet pulls."
  labels        = local.labels

  depends_on = [google_project_service.apis]
}

resource "google_artifact_registry_repository_iam_member" "readers" {
  for_each = {
    nodes  = "serviceAccount:${google_service_account.nodes.email}"
    atelet = local.workload_principal["atelet"]
  }

  project    = var.project_id
  location   = var.region
  repository = google_artifact_registry_repository.environments.repository_id
  role       = "roles/artifactregistry.reader"
  member     = each.value
}

resource "google_artifact_registry_repository_iam_member" "writer" {
  project    = var.project_id
  location   = var.region
  repository = google_artifact_registry_repository.environments.repository_id
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.registry_push.email}"
}
