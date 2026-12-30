# ==============================================================================
# outputs.tf - what the later phases need
# ------------------------------------------------------------------------------
# ==============================================================================

output "project" { value = local.project }
output "region" { value = local.region }
output "zone" { value = var.zone }
output "labels" { value = local.labels }
output "network" { value = google_compute_network.lab.id }
output "network_name" { value = google_compute_network.lab.name }
output "gke_subnet" { value = google_compute_subnetwork.gke.id }
output "dc_ip" { value = module.mini_ad.dns_server }
