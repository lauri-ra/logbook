resource "google_artifact_registry_repository" "repo" {
  location      = var.region
  repository_id = "logbook"
  format        = "DOCKER"
  description   = "Logbook backend container images"
  depends_on    = [time_sleep.wait_for_apis]

  # GAP (fill later): cleanup_policies to expire old image tags, and a
  # google_cloudbuild_trigger wired to the Git repo for CI/CD. Images are built
  # and pushed manually for now (see README).
}

resource "google_cloud_run_v2_service" "api" {
  name     = "logbook-api"
  location = var.region
  ingress  = "INGRESS_TRAFFIC_ALL" # public; our bearer token guards /sync/*

  template {
    service_account = google_service_account.run.email

    scaling {
      min_instance_count = 0 # scale to zero
      max_instance_count = 2
    }

    containers {
      image = var.image

      ports {
        container_port = 8080
      }

      env {
        name = "API_TOKEN"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.api_token.secret_id
            version = "latest"
          }
        }
      }

      env {
        name = "DATABASE_URL"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.database_url.secret_id
            version = "latest"
          }
        }
      }

      volume_mounts {
        name       = "cloudsql"
        mount_path = "/cloudsql"
      }
    }

    volumes {
      name = "cloudsql"
      cloud_sql_instance {
        instances = [google_sql_database_instance.main.connection_name]
      }
    }
  }

  depends_on = [
    time_sleep.wait_for_apis,
    google_secret_manager_secret_version.api_token,
    google_secret_manager_secret_version.database_url,
    google_secret_manager_secret_iam_member.api_token_access,
    google_secret_manager_secret_iam_member.database_url_access,
  ]
}

# GAP (fill later): a custom domain via google_cloud_run_domain_mapping. The
# default *.run.app URL is used for now.

# Public invocation — the iOS client authenticates with the app bearer token,
# not GCP IAM. (Org policies may block allUsers; see README if this errors.)
resource "google_cloud_run_v2_service_iam_member" "public" {
  name     = google_cloud_run_v2_service.api.name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# Migration job: the image self-migrates via the `migrate` subcommand (embedded
# SQL). Terraform creates the job; run it on demand after deploying the real
# image — `make migrate-prod` (gcloud run jobs execute logbook-migrate).
resource "google_cloud_run_v2_job" "migrate" {
  name     = "logbook-migrate"
  location = var.region

  template {
    template {
      service_account = google_service_account.run.email

      containers {
        image = var.image
        args  = ["migrate"] # appended to the /server entrypoint → `/server migrate`

        env {
          name = "DATABASE_URL"
          value_source {
            secret_key_ref {
              secret  = google_secret_manager_secret.database_url.secret_id
              version = "latest"
            }
          }
        }

        volume_mounts {
          name       = "cloudsql"
          mount_path = "/cloudsql"
        }
      }

      volumes {
        name = "cloudsql"
        cloud_sql_instance {
          instances = [google_sql_database_instance.main.connection_name]
        }
      }
    }
  }

  depends_on = [
    time_sleep.wait_for_apis,
    google_secret_manager_secret_version.database_url,
    google_secret_manager_secret_iam_member.database_url_access,
  ]
}
