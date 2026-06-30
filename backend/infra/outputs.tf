output "service_url" {
  description = "Public URL of the Cloud Run service."
  value       = google_cloud_run_v2_service.api.uri
}

output "sql_connection_name" {
  description = "Cloud SQL instance connection name (project:region:instance)."
  value       = google_sql_database_instance.main.connection_name
}

output "artifact_registry_repo" {
  description = "Docker image prefix for builds/pushes."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.repo.repository_id}"
}

output "db_password" {
  description = "DB password (for running migrations via the Cloud SQL Auth Proxy)."
  value       = random_password.db_password.result
  sensitive   = true
}

output "api_token_command" {
  description = "Command to read the API bearer token (for the iOS client / smoke tests)."
  value       = "gcloud secrets versions access latest --secret=${google_secret_manager_secret.api_token.secret_id}"
}
