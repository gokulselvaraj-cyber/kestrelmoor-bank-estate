locals {
  workloads = ["accounts-service", "payments-service", "customer-service", "cards-service",
               "notification-consumer", "gateway-bff", "statements-batch", "arrears-batch"]
}

resource "google_service_account" "workload" {
  for_each     = toset(local.workloads)
  account_id   = "${each.key}-${var.environment}"
  display_name = "${each.key} (${var.environment})"
}

resource "google_service_account_iam_member" "workload_identity" {
  for_each           = google_service_account.workload
  service_account_id = each.value.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[retail/${each.key}]"
}

resource "google_storage_bucket_iam_member" "statements_writer" {
  bucket = google_storage_bucket.statements.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.workload["statements-batch"].email}"
}

resource "google_storage_bucket_iam_member" "statements_reader" {
  bucket = google_storage_bucket.statements.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.workload["accounts-service"].email}"
}

resource "google_project_iam_member" "sql_client" {
  for_each = toset(["accounts-service", "payments-service", "customer-service", "cards-service",
                    "statements-batch", "arrears-batch"])
  project  = var.project_id
  role     = "roles/cloudsql.client"
  member   = "serviceAccount:${google_service_account.workload[each.key].email}"
}
