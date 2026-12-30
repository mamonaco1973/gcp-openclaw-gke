# ==============================================================================
# gke.tf - the Kubernetes cluster
# ------------------------------------------------------------------------------
# One permanent node runs ShinyProxy, LiteLLM and the cluster's own services.
# Session nodes come and go (node_pools.tf).
#
# Dataplane V2 is Google's build of Cilium. It enforces the network policies
# that keep sessions apart.
# ==============================================================================

# The nodes' identity: pull images, write logs, nothing else.
resource "google_service_account" "nodes" {
  account_id   = "openclaw-gke-nodes"
  display_name = "OpenClaw lab cluster nodes"
}

resource "google_project_iam_member" "nodes" {
  project = local.dir.project
  role    = "roles/container.defaultNodeServiceAccount"
  member  = google_service_account.nodes.member
}

resource "google_artifact_registry_repository_iam_member" "pull_images" {
  repository = local.images.repository
  location   = local.dir.region
  role       = "roles/artifactregistry.reader"
  member     = google_service_account.nodes.member
}

resource "google_container_cluster" "lab" {
  name     = "openclaw-gke"
  location = local.dir.zone

  network    = local.dir.network
  subnetwork = local.dir.gke_subnet

  deletion_protection = false
  datapath_provider   = "ADVANCED_DATAPATH"

  # Every node is in node_pools.tf.
  initial_node_count = 0

  release_channel {
    channel = "REGULAR"
  }

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes = true
  }

  # Lets a pod prove who it is to Google, so LiteLLM needs no key.
  workload_identity_config {
    workload_pool = "${local.dir.project}.svc.id.goog"
  }

  # Name lookups go to pods, which the session policy can name. The other
  # choices answer on the metadata address, which sessions must not reach.
  dns_config {
    cluster_dns = "PLATFORM_DEFAULT"
  }

  addons_config {
    gcp_filestore_csi_driver_config {
      enabled = true
    }
    dns_cache_config {
      enabled = false
    }
  }

  # No metrics collectors: they would take a good part of the one node.
  logging_config {
    enable_components = ["SYSTEM_COMPONENTS", "WORKLOADS"]
  }
  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]
    managed_prometheus {
      enabled = false
    }
  }

  depends_on = [google_project_iam_member.nodes]
}

output "cluster_name" { value = google_container_cluster.lab.name }
