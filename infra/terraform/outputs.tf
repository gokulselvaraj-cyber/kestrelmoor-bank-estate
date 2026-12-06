output "cluster_name" {
  value = google_container_cluster.retail.name
}

output "sql_connection_name" {
  value = google_sql_database_instance.kmbank.connection_name
}

output "statements_bucket" {
  value = google_storage_bucket.statements.name
}
