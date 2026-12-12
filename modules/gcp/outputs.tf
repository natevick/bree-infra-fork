output "project_id" {
  value = var.project_id
}

output "region" {
  value = var.region
}

output "cluster_name" {
  value = google_container_cluster.main.name
}

output "cluster_location" {
  value = google_container_cluster.main.location
}

output "cluster_dns_endpoint" {
  value = google_container_cluster.main.control_plane_endpoints_config[0].dns_endpoint_config[0].endpoint
}

output "system_pool" {
  value = google_container_node_pool.system.name
}

output "sandbox_pool" {
  value = google_container_node_pool.sandbox.name
}

output "build_pool" {
  value = google_container_node_pool.build.name
}

output "ingress_address" {
  value = google_compute_global_address.ingress.address
}

output "ingress_address_name" {
  value = google_compute_global_address.ingress.name
}

output "sql_instance" {
  value = google_sql_database_instance.main.name
}

output "sql_connection_name" {
  value = google_sql_database_instance.main.connection_name
}

output "sql_private_ip" {
  value = google_sql_database_instance.main.private_ip_address
}

output "bree_database" {
  value = google_sql_database.bree.name
}

output "bree_database_user" {
  value = local.database_users["bree"]
}

output "bree_database_service_account" {
  value = google_service_account.bree_db.email
}

output "substrate_database" {
  value = google_sql_database.substrate.name
}

output "substrate_database_user" {
  value = local.database_users["substrate"]
}

output "substrate_database_service_account" {
  value = google_service_account.substrate.email
}

output "snapshot_location" {
  value = "gs://${google_storage_bucket.snapshots.name}/snapshots/"
}

output "snapshot_transfer_service_account_name" {
  value = google_service_account.snapshot_transfer.account_id
}

output "registry_host" {
  value = "${var.region}-docker.pkg.dev"
}

output "registry_prefix" {
  value = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.environments.repository_id}"
}

output "registry_token_service_account" {
  value = google_service_account.registry_token.email
}

output "registry_push_service_account" {
  value = google_service_account.registry_push.email
}
