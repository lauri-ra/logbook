provider "google" {
  project = var.project_id
  region  = var.region
}

# GAP (fill later): this config assumes the GCP project already exists with
# billing enabled (created in the console for a personal account). To manage the
# project itself in Terraform, add a `billing_account` variable and uncomment:
#
#   resource "google_project" "logbook" {
#     name            = "logbook"
#     project_id      = var.project_id
#     billing_account = var.billing_account
#   }

# --- APIs ------------------------------------------------------------------

locals {
  apis = [
    "run.googleapis.com",
    "sqladmin.googleapis.com",
    "artifactregistry.googleapis.com",
    "secretmanager.googleapis.com",
    "cloudbuild.googleapis.com",
    "iam.googleapis.com",
  ]
}

resource "google_project_service" "apis" {
  for_each           = toset(local.apis)
  service            = each.value
  disable_on_destroy = false
}

# A freshly-enabled API can take up to a minute to propagate; without this wait
# the first apply can fail with "API ... has not been used / is disabled".
# Dependent resources wait on this rather than on google_project_service.
resource "time_sleep" "wait_for_apis" {
  depends_on      = [google_project_service.apis]
  create_duration = "60s"
}

# --- Generated secrets ------------------------------------------------------

# The bearer token guarding /sync/* and the DB password. special=false keeps
# them safe to embed in a header and a URL without escaping.
resource "random_password" "api_token" {
  length  = 48
  special = false
}

resource "random_password" "db_password" {
  length  = 32
  special = false
}

# Cloud Run reaches Cloud SQL through the connector's Unix socket.
locals {
  database_url = "postgres://${google_sql_user.app.name}:${random_password.db_password.result}@/${google_sql_database.app.name}?host=/cloudsql/${google_sql_database_instance.main.connection_name}"
}

resource "google_secret_manager_secret" "api_token" {
  secret_id = "logbook-api-token"
  replication {
    auto {}
  }
  depends_on = [time_sleep.wait_for_apis]
}

resource "google_secret_manager_secret_version" "api_token" {
  secret      = google_secret_manager_secret.api_token.id
  secret_data = random_password.api_token.result
}

resource "google_secret_manager_secret" "database_url" {
  secret_id = "logbook-database-url"
  replication {
    auto {}
  }
  depends_on = [time_sleep.wait_for_apis]
}

resource "google_secret_manager_secret_version" "database_url" {
  secret      = google_secret_manager_secret.database_url.id
  secret_data = local.database_url
}

# --- Cloud Run service account + IAM ---------------------------------------

resource "google_service_account" "run" {
  account_id   = "logbook-run"
  display_name = "Logbook Cloud Run service"
  depends_on   = [time_sleep.wait_for_apis]
}

resource "google_project_iam_member" "run_sql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.run.email}"
}

resource "google_secret_manager_secret_iam_member" "api_token_access" {
  secret_id = google_secret_manager_secret.api_token.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.run.email}"
}

resource "google_secret_manager_secret_iam_member" "database_url_access" {
  secret_id = google_secret_manager_secret.database_url.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.run.email}"
}
