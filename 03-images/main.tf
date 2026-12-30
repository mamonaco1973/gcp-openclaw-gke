# ==============================================================================
# main.tf - provider, and what phase 01 built
# ------------------------------------------------------------------------------
# ==============================================================================

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }
}

data "terraform_remote_state" "directory" {
  backend = "local"
  config  = { path = "${path.module}/../01-directory/terraform.tfstate" }
}

locals {
  dir = data.terraform_remote_state.directory.outputs
}

provider "google" {
  project        = local.dir.project
  region         = local.dir.region
  zone           = local.dir.zone
  credentials    = file("${path.module}/../credentials.json")
  default_labels = local.dir.labels
}
