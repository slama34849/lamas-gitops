terraform {
  required_version = ">= 1.4"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }

  # State is stored locally (terraform.tfstate) for now. Once you're comfortable,
  # move it to a GCS bucket so it's not lost if your laptop dies:
  # backend "gcs" {
  #   bucket = "<your-state-bucket>"
  #   prefix = "gke"
  # }
}

# Authenticates using Application Default Credentials
# (`gcloud auth application-default login`).
provider "google" {
  project = var.project_id
  region  = var.region
}
