variable "project_id" {
  type        = string
  description = "Existing GCP project id (create the project + enable billing first)."
}

variable "region" {
  type        = string
  description = "Region for all resources."
  default     = "europe-north1"
}

variable "db_tier" {
  type        = string
  description = "Cloud SQL machine tier. db-f1-micro is the cheapest shared-core option."
  default     = "db-f1-micro"
}

variable "db_version" {
  type        = string
  description = "Cloud SQL Postgres version (match local dev; fall back to POSTGRES_16 if 17 is unavailable in-region)."
  default     = "POSTGRES_17"
}

variable "image" {
  type        = string
  description = "Container image for Cloud Run. Defaults to a placeholder so the first apply succeeds before you push the real image."
  default     = "us-docker.pkg.dev/cloudrun/container/hello"
}
