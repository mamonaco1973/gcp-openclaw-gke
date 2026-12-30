# ==============================================================================
# registry.tf - the registry for the five images
# ------------------------------------------------------------------------------
# Private: the cluster pulls with its own identity (phase 04), and apply.sh
# pushes with the caller's login.
# ==============================================================================

resource "google_artifact_registry_repository" "lab" {
  repository_id = "openclaw-gke"
  location      = local.dir.region
  format        = "DOCKER"
}

output "repository" { value = google_artifact_registry_repository.lab.name }
output "registry_host" { value = "${local.dir.region}-docker.pkg.dev" }
output "registry" {
  value = join("/", ["${local.dir.region}-docker.pkg.dev", local.dir.project,
  google_artifact_registry_repository.lab.repository_id])
}
