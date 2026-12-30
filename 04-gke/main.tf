# ==============================================================================
# main.tf - provider, and what phases 01 and 03 built
# ------------------------------------------------------------------------------
# ==============================================================================

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

data "terraform_remote_state" "directory" {
  backend = "local"
  config  = { path = "${path.module}/../01-directory/terraform.tfstate" }
}

data "terraform_remote_state" "images" {
  backend = "local"
  config  = { path = "${path.module}/../03-images/terraform.tfstate" }
}

locals {
  images = data.terraform_remote_state.images.outputs
  dir    = data.terraform_remote_state.directory.outputs
}

provider "google" {
  project        = local.dir.project
  region         = local.dir.region
  zone           = local.dir.zone
  credentials    = file("${path.module}/../credentials.json")
  default_labels = local.dir.labels
}
