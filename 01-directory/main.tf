# ==============================================================================
# main.tf - provider
# ------------------------------------------------------------------------------
# Everything is named openclaw-gke and labelled lab = gcp-openclaw-gke. The
# leftover check in destroy.sh depends on the name.
# ==============================================================================

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }
}

locals {
  credentials = jsondecode(file("${path.module}/../credentials.json"))
  project     = local.credentials.project_id
  region      = join("-", slice(split("-", var.zone), 0, 2))
  labels      = { lab = "gcp-openclaw-gke" }
}

provider "google" {
  project        = local.project
  region         = local.region
  zone           = var.zone
  credentials    = file("${path.module}/../credentials.json")
  default_labels = local.labels
}
