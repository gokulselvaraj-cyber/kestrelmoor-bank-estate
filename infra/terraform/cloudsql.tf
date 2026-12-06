resource "google_sql_database_instance" "kmbank" {
  name             = "kmbank-${var.environment}"
  database_version = "POSTGRES_15"
  region           = var.region

  settings {
    tier              = var.db_tier
    availability_type = var.db_high_availability ? "REGIONAL" : "ZONAL"

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.retail.id
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      start_time                     = "01:00"
      location                       = var.region
      transaction_log_retention_days = 7
    }

    database_flags {
      name  = "log_min_duration_statement"
      value = "500"
    }
  }

  deletion_protection = var.environment == "prod"
  depends_on          = [google_service_networking_connection.private_services]
}

resource "google_sql_database" "kmbank" {
  name     = "kmbank"
  instance = google_sql_database_instance.kmbank.name
}
