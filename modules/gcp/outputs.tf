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
