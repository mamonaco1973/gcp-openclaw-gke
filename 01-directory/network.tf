# ==============================================================================
# network.tf - the VPC
# ------------------------------------------------------------------------------
#   ad         10.0.0.0/25     the domain controller
#   filestore  10.0.1.0/29     the shared file system (phase 02)
#   gke        10.0.2.0/23     cluster nodes
#     pods     10.244.0.0/16
#     services 10.245.0.0/20
#
# No server has a public address. The load balancer is the only way in, and
# outbound traffic leaves through Cloud NAT.
# ==============================================================================

resource "google_compute_network" "lab" {
  name                    = "openclaw-gke-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "ad" {
  name                     = "openclaw-gke-ad"
  network                  = google_compute_network.lab.id
  region                   = local.region
  ip_cidr_range            = "10.0.0.0/25"
  private_ip_google_access = true
}

resource "google_compute_subnetwork" "gke" {
  name                     = "openclaw-gke-nodes"
  network                  = google_compute_network.lab.id
  region                   = local.region
  ip_cidr_range            = "10.0.2.0/23"
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "10.244.0.0/16"
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "10.245.0.0/20"
  }
}

resource "google_compute_router" "lab" {
  name    = "openclaw-gke-router"
  network = google_compute_network.lab.id
  region  = local.region
}

resource "google_compute_router_nat" "lab" {
  name                               = "openclaw-gke-nat"
  router                             = google_compute_router.lab.name
  region                             = local.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}
