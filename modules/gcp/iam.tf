resource "google_service_account" "nodes" {
  project      = var.project_id
  account_id   = "${var.name}-nodes"
  display_name = "Bree GKE nodes"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "bree_db" {
  project      = var.project_id
  account_id   = "${var.name}-db"
  display_name = "Bree core's Cloud SQL login"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "substrate" {
  project      = var.project_id
  account_id   = "${var.name}-substrate"
  display_name = "Substrate's API server: Cloud SQL login and snapshot copies"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "snapshot_transfer" {
  project      = var.project_id
  account_id   = "${var.name}-snapshots"
  display_name = "Substrate snapshot transfers, downscoped per actor"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "registry_token" {
  project      = var.project_id
  account_id   = "${var.name}-registry"
  display_name = "Mints the builder's Artifact Registry token"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "registry_push" {
  project      = var.project_id
  account_id   = "${var.name}-registry-push"
  display_name = "Pushes Bree's environment images"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "nodes" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = "serviceAccount:${google_service_account.nodes.email}"
}

resource "google_project_iam_member" "database_login" {
  for_each = {
    for pair in setproduct(["bree", "substrate"], ["roles/cloudsql.client", "roles/cloudsql.instanceUser"]) :
    "${pair[0]} ${pair[1]}" => { who = pair[0], role = pair[1] }
  }

  project = var.project_id
  role    = each.value.role
  member  = "serviceAccount:${each.value.who == "bree" ? google_service_account.bree_db.email : google_service_account.substrate.email}"
}

resource "google_service_account_iam_member" "bree_db_workload_identity" {
  for_each = toset(["bree-core", "bree-migrate"])

  service_account_id = google_service_account.bree_db.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${local.cluster_pool}[${local.bree_namespace}/${each.key}]"
}

resource "google_service_account_iam_member" "substrate_workload_identity" {
  service_account_id = google_service_account.substrate.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${local.cluster_pool}[${local.substrate_namespace}/ate-api-server]"
}

resource "google_service_account_iam_member" "registry_token_workload_identity" {
  service_account_id = google_service_account.registry_token.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${local.cluster_pool}[${local.bree_namespace}/bree-registry-token]"
}

resource "google_service_account_iam_member" "registry_token_push" {
  service_account_id = google_service_account.registry_push.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:${google_service_account.registry_token.email}"
}

resource "google_service_account_iam_member" "snapshot_transfer_creators" {
  for_each = {
    substrate_gsa       = "serviceAccount:${google_service_account.substrate.email}"
    api_server_identity = local.workload_principal["ate-api-server"]
  }

  service_account_id = google_service_account.snapshot_transfer.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = each.value
}
