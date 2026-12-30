# ==============================================================================
# main.tf - providers, and what earlier phases built
# ------------------------------------------------------------------------------
# A separate phase from 04 so the Kubernetes provider is set up from a cluster
# that already exists. No kubeconfig is needed.
# ==============================================================================

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
  }
}

data "terraform_remote_state" "phase" {
  for_each = toset(["01-directory", "02-storage", "03-images", "04-gke"])

  backend = "local"
  config  = { path = "${path.module}/../${each.key}/terraform.tfstate" }
}

locals {
  dir     = data.terraform_remote_state.phase["01-directory"].outputs
  storage = data.terraform_remote_state.phase["02-storage"].outputs
  images  = data.terraform_remote_state.phase["03-images"].outputs
  gke     = data.terraform_remote_state.phase["04-gke"].outputs
}

provider "google" {
  project     = local.dir.project
  region      = local.dir.region
  zone        = local.dir.zone
  credentials = file("${path.module}/../credentials.json")
}

data "google_client_config" "current" {}

data "google_container_cluster" "lab" {
  name     = local.gke.cluster_name
  location = local.dir.zone
}

provider "kubernetes" {
  host  = "https://${data.google_container_cluster.lab.endpoint}"
  token = data.google_client_config.current.access_token
  cluster_ca_certificate = base64decode(
    data.google_container_cluster.lab.master_auth[0].cluster_ca_certificate
  )
}

# Copied into a Kubernetes Secret (shinyproxy.tf).
data "google_secret_manager_secret_version" "shinyproxy_ldap" {
  secret = "openclaw-gke-shinyproxy"
}

# ==============================================================================
# DERIVED VALUES
# ==============================================================================

locals {
  # By address, so sign-in doesn't depend on pods resolving the AD domain.
  ldap_url     = "ldap://${local.dir.dc_ip}:389"
  ldap_bind_dn = "CN=ShinyProxy Service,${var.user_base_dn}"

  web_image        = "${local.images.registry}/openclaw-web:${var.image_tag}"
  vscode_image     = "${local.images.registry}/openclaw-vscode:${var.image_tag}"
  openclaw_image   = "${local.images.registry}/openclaw-session:${var.image_tag}"
  litellm_image    = "${local.images.registry}/openclaw-litellm:${var.image_tag}"
  shinyproxy_image = "${local.images.registry}/openclaw-shinyproxy:${var.image_tag}"

  # ShinyProxy, LiteLLM and every session pod run here.
  namespace = "openclaw"

  shinyproxy_labels = { "app.kubernetes.io/name" = "shinyproxy" }
  litellm_labels    = { "app.kubernetes.io/name" = "litellm" }
}
