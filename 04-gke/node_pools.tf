# ==============================================================================
# node_pools.tf - one permanent server, and servers for sessions on demand
# ------------------------------------------------------------------------------
#   system    always one, for ShinyProxy, LiteLLM and the cluster's services
#   sessions  none until someone opens an app, two at most
#
# The first session starts an 8 vCPU server, and the next ones open on it in
# seconds with the images already there. GKE removes a server about ten minutes
# after its last session ends. Two servers hold about six OpenClaw sessions.
# ==============================================================================

locals {
  node_pools = {
    system   = { machine = "e2-standard-4", min = 1, max = 1 }
    sessions = { machine = "n2-standard-8", min = 0, max = 2 }
  }
}

resource "google_container_node_pool" "lab" {
  for_each = local.node_pools

  name               = each.key
  cluster            = google_container_cluster.lab.id
  initial_node_count = each.value.min

  autoscaling {
    min_node_count = each.value.min
    max_node_count = each.value.max
  }

  node_config {
    machine_type    = each.value.machine
    disk_type       = "pd-balanced"
    disk_size_gb    = 100
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    resource_labels = local.dir.labels

    # Pods get their own identity, never the node's.
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    # Keeps everything but sessions off these nodes. The session pod patches in
    # application.yml tolerate it.
    dynamic "taint" {
      for_each = each.key == "sessions" ? [1] : []
      content {
        key    = "shinyproxy/session"
        value  = "true"
        effect = "NO_SCHEDULE"
      }
    }
  }

  # The autoscaler changes this.
  lifecycle {
    ignore_changes = [initial_node_count]
  }

  depends_on = [google_artifact_registry_repository_iam_member.pull_images]
}
