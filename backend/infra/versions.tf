terraform {
  required_version = ">= 1.6"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
  }
  # State is local for now. For durability/teamwork, switch to a GCS backend:
  #   backend "gcs" { bucket = "<your-tf-state-bucket>" prefix = "logbook/backend" }
}
