# ==============================================================================
# ingress.tf - the public HTTPS entrance
# ------------------------------------------------------------------------------
# GKE turns the Ingress into a Google Cloud load balancer that sends straight
# to the ShinyProxy pod. The two extra objects hold what an Ingress has no
# fields for: timeouts and the health check, and the HTTPS rules.
# ==============================================================================

resource "kubernetes_manifest" "backend_config" {
  manifest = {
    apiVersion = "cloud.google.com/v1"
    kind       = "BackendConfig"
    metadata = {
      name      = "shinyproxy"
      namespace = kubernetes_namespace_v1.shinyproxy.metadata[0].name
    }

    spec = {
      # A chat is one long connection, cut off after this many seconds. One day
      # is the most Google allows.
      timeoutSec = 86400

      healthCheck = {
        type        = "HTTP"
        port        = 9090
        requestPath = "/actuator/health"
      }
    }
  }
}

resource "kubernetes_manifest" "frontend_config" {
  manifest = {
    apiVersion = "networking.gke.io/v1beta1"
    kind       = "FrontendConfig"
    metadata = {
      name      = "shinyproxy"
      namespace = kubernetes_namespace_v1.shinyproxy.metadata[0].name
    }

    spec = {
      sslPolicy       = local.gke.gateway_ssl_policy
      redirectToHttps = { enabled = true }
    }
  }
}

resource "kubernetes_service_v1" "shinyproxy" {
  metadata {
    name      = "shinyproxy"
    namespace = kubernetes_namespace_v1.shinyproxy.metadata[0].name

    annotations = {
      # Send to the pod itself, not by way of a node.
      "cloud.google.com/neg" = jsonencode({ ingress = true })
      "cloud.google.com/backend-config" = jsonencode({
        default = kubernetes_manifest.backend_config.manifest.metadata.name
      })
    }
  }

  spec {
    selector = local.shinyproxy_labels

    port {
      name        = "http"
      port        = 8080
      target_port = "http"
    }
  }

  # GKE records its progress here.
  lifecycle {
    ignore_changes = [metadata[0].annotations["cloud.google.com/neg-status"]]
  }
}

resource "kubernetes_ingress_v1" "shinyproxy" {
  wait_for_load_balancer = true

  metadata {
    name      = "shinyproxy"
    namespace = kubernetes_namespace_v1.shinyproxy.metadata[0].name

    annotations = {
      "kubernetes.io/ingress.class"                 = "gce"
      "kubernetes.io/ingress.global-static-ip-name" = local.gke.gateway_address_name
      "ingress.gcp.kubernetes.io/pre-shared-cert"   = local.gke.gateway_certificate
      "networking.gke.io/v1beta1.FrontendConfig" = (
        kubernetes_manifest.frontend_config.manifest.metadata.name
      )
    }
  }

  spec {
    default_backend {
      service {
        name = kubernetes_service_v1.shinyproxy.metadata[0].name
        port {
          number = 8080
        }
      }
    }
  }

  # GKE lists what it built here.
  lifecycle {
    ignore_changes = [
      metadata[0].annotations["ingress.kubernetes.io/backends"],
      metadata[0].annotations["ingress.kubernetes.io/forwarding-rule"],
      metadata[0].annotations["ingress.kubernetes.io/https-forwarding-rule"],
      metadata[0].annotations["ingress.kubernetes.io/https-target-proxy"],
      metadata[0].annotations["ingress.kubernetes.io/redirect-url-map"],
      metadata[0].annotations["ingress.kubernetes.io/ssl-cert"],
      metadata[0].annotations["ingress.kubernetes.io/target-proxy"],
      metadata[0].annotations["ingress.kubernetes.io/url-map"],
    ]
  }
}
