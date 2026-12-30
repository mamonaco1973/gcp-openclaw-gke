# ==============================================================================
# gateway.tf - address and certificate for the public HTTPS entrance
# ------------------------------------------------------------------------------
# The load balancer itself comes from an Ingress in phase 05. Its address and
# certificate are made here, because ShinyProxy has to know the address before
# it starts.
# ==============================================================================

resource "google_compute_global_address" "gateway" {
  name = "openclaw-gke-gateway"
}

resource "tls_private_key" "gateway" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Self-signed, so the browser warns once.
resource "tls_self_signed_cert" "gateway" {
  private_key_pem       = tls_private_key.gateway.private_key_pem
  validity_period_hours = 8760
  ip_addresses          = [google_compute_global_address.gateway.address]
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]

  subject {
    common_name = google_compute_global_address.gateway.address
  }
}

resource "google_compute_ssl_certificate" "gateway" {
  name        = "openclaw-gke-gateway"
  private_key = tls_private_key.gateway.private_key_pem
  certificate = tls_self_signed_cert.gateway.cert_pem
}

resource "google_compute_ssl_policy" "gateway" {
  name            = "openclaw-gke-gateway"
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"
}

output "gateway_address_name" { value = google_compute_global_address.gateway.name }
output "gateway_certificate" { value = google_compute_ssl_certificate.gateway.name }
output "gateway_ssl_policy" { value = google_compute_ssl_policy.gateway.name }
output "public_host" { value = google_compute_global_address.gateway.address }
