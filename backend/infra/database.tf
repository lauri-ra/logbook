resource "google_sql_database_instance" "main" {
  name             = "logbook-pg"
  database_version = var.db_version
  region           = var.region
  depends_on       = [time_sleep.wait_for_apis]

  settings {
    tier              = var.db_tier
    edition           = "ENTERPRISE" # shared-core tiers (db-f1-micro) require ENTERPRISE
    availability_type = "ZONAL"      # no HA — cheapest, fine for single-user
    disk_size         = 10
    disk_autoresize   = true

    backup_configuration {
      enabled = true
      # GAP (fill later): point_in_time_recovery_enabled = true for PITR.
      # Basic daily backups only for now.
    }
  }

  # Terraform guard against accidental destroy. Flip to false before `destroy`.
  deletion_protection = true

  # GAP (fill later): private IP via a VPC + Service Networking. For now the
  # Cloud Run connector reaches the instance over its managed public endpoint
  # (encrypted, IAM-gated), which is fine for a single-user app.
  # NOTE: a deleted Cloud SQL instance name is reserved for ~1 week — if you
  # destroy then recreate, either wait it out or append a random suffix to name.
}

resource "google_sql_database" "app" {
  name     = "logbook"
  instance = google_sql_database_instance.main.name
}

resource "google_sql_user" "app" {
  name     = "logbook"
  instance = google_sql_database_instance.main.name
  password = random_password.db_password.result
}
