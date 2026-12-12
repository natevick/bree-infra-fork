resource "google_sql_database_instance" "main" {
  project             = var.project_id
  name                = "${var.name}-pg"
  region              = var.region
  database_version    = var.sql_database_version
  deletion_protection = var.sql_deletion_protection

  settings {
    tier                        = var.sql_tier
    edition                     = "ENTERPRISE"
    availability_type           = var.sql_high_availability ? "REGIONAL" : "ZONAL"
    disk_size                   = var.sql_disk_size_gb
    disk_autoresize             = true
    disk_type                   = "PD_SSD"
    deletion_protection_enabled = var.sql_deletion_protection
    user_labels                 = local.labels

    database_flags {
      name  = "cloudsql.iam_authentication"
      value = "on"
    }

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.main.id
      ssl_mode        = "ENCRYPTED_ONLY"
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
    }
  }

  depends_on = [google_service_networking_connection.private_services]
}

resource "google_sql_database" "bree" {
  project  = var.project_id
  instance = google_sql_database_instance.main.name
  name     = "bree"

  depends_on = [google_sql_user.iam]
}

resource "google_sql_database" "substrate" {
  project  = var.project_id
  instance = google_sql_database_instance.main.name
  name     = "atepg"

  depends_on = [google_sql_user.iam]
}

resource "google_sql_user" "iam" {
  for_each = local.database_users

  project  = var.project_id
  instance = google_sql_database_instance.main.name
  name     = each.value
  type     = "CLOUD_IAM_SERVICE_ACCOUNT"
}
