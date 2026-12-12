resource "google_container_cluster" "main" {
  project             = var.project_id
  name                = var.name
  location            = var.region
  node_locations      = local.zones
  min_master_version  = var.kubernetes_version
  deletion_protection = var.cluster_deletion_protection
  resource_labels     = local.labels

  network    = google_compute_network.main.id
  subnetwork = google_compute_subnetwork.nodes.id

  remove_default_node_pool = true
  initial_node_count       = 1

  node_config {
    service_account = google_service_account.nodes.email
  }

  datapath_provider = "ADVANCED_DATAPATH"

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes = true
  }

  control_plane_endpoints_config {
    dns_endpoint_config {
      allow_external_traffic = true
    }
    ip_endpoints_config {
      enabled = false
    }
  }

  workload_identity_config {
    workload_pool = local.workload_pool
  }

  release_channel {
    channel = "REGULAR"
  }

  maintenance_policy {
    daily_maintenance_window {
      start_time = "03:00"
    }

    maintenance_exclusion {
      exclusion_name = "no-node-upgrades"
      start_time     = timestamp()

      exclusion_options {
        scope             = "NO_MINOR_OR_NODE_UPGRADES"
        end_time_behavior = "UNTIL_END_OF_SUPPORT"
      }
    }
  }

  lifecycle {
    ignore_changes = [maintenance_policy]
  }

  depends_on = [google_project_service.apis]
}

resource "google_container_node_pool" "system" {
  project        = var.project_id
  name           = "system"
  cluster        = google_container_cluster.main.id
  node_locations = local.zones
  node_count     = var.system_nodes_per_zone

  node_config {
    machine_type    = var.system_machine_type
    image_type      = "COS_CONTAINERD"
    disk_type       = "pd-balanced"
    disk_size_gb    = 100
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    labels          = { "ate.dev/workloadType" = "ate-system-infra" }

    taint {
      key    = "ate.dev/workloadType"
      value  = "ate-system-infra"
      effect = "NO_SCHEDULE"
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }
}

resource "google_container_node_pool" "sandbox" {
  project        = var.project_id
  name           = "sandbox"
  cluster        = google_container_cluster.main.id
  node_locations = local.zones
  node_count     = var.sandbox_nodes_per_zone

  node_config {
    machine_type    = var.sandbox_machine_type
    image_type      = "COS_CONTAINERD"
    disk_type       = "pd-ssd"
    disk_size_gb    = var.sandbox_disk_size_gb
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    taint {
      key    = "ate.dev/sandboxClass"
      value  = "gvisor"
      effect = "NO_SCHEDULE"
    }

    linux_node_config {
      cgroup_mode = "CGROUP_MODE_V2"
      sysctls = {
        "net.ipv4.neigh.default.gc_thresh1" = "4096"
        "net.ipv4.neigh.default.gc_thresh2" = "16384"
        "net.ipv4.neigh.default.gc_thresh3" = "32768"
        "fs.inotify.max_user_instances"     = "65536"
        "fs.inotify.max_user_watches"       = "1048576"
      }
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }
}

resource "google_container_node_pool" "build" {
  project        = var.project_id
  name           = "build"
  cluster        = google_container_cluster.main.id
  node_locations = local.zones
  node_count     = var.build_nodes_per_zone

  node_config {
    machine_type    = var.build_machine_type
    image_type      = "COS_CONTAINERD"
    disk_type       = "pd-balanced"
    disk_size_gb    = var.build_disk_size_gb
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }
}
