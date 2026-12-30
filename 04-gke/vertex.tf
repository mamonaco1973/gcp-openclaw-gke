# ==============================================================================
# vertex.tf - permission to call Gemini
# ------------------------------------------------------------------------------
# Given to one Kubernetes service account, litellm in the openclaw namespace,
# and to nothing else in the cluster. There is no key to store: Google accepts
# the token Kubernetes gives that pod.
# ==============================================================================

data "google_project" "lab" {}

resource "google_project_iam_member" "litellm" {
  project = local.dir.project
  role    = "roles/aiplatform.user"
  member = join("", [
    "principal://iam.googleapis.com/projects/${data.google_project.lab.number}",
    "/locations/global/workloadIdentityPools/${local.dir.project}.svc.id.goog",
    "/subject/ns/openclaw/sa/litellm"
  ])

  # The cluster makes the identity pool, the first time a project has one.
  depends_on = [google_container_cluster.lab]
}
