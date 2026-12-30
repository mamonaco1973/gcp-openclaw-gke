# ==============================================================================
# ad.tf - the mini-AD domain controller
# ------------------------------------------------------------------------------
# One Samba server running Active Directory: sign-in, group membership, and the
# user and group numbers the sessions run under.
# ==============================================================================

# The server's own identity. It is given no roles, so a break-in there gains
# nothing in the project.
resource "google_service_account" "dc" {
  account_id   = "openclaw-gke-dc"
  display_name = "OpenClaw lab domain controller"
}

module "mini_ad" {
  source = "github.com/mamonaco1973/module-gcp-mini-ad"

  zone              = var.zone
  netbios           = var.netbios
  realm             = var.realm
  dns_zone          = var.dns_zone
  user_base_dn      = var.user_base_dn
  users_json        = local.users_json
  ad_admin_password = random_password.service["admin"].result
  network           = google_compute_network.lab.id
  subnetwork        = google_compute_subnetwork.ad.id
  email             = google_service_account.dc.email

  # The server downloads Samba on first boot.
  depends_on = [google_compute_router_nat.lab]
}

locals {
  users_json = templatefile("./scripts/users.json.template", {
    USER_BASE_DN        = var.user_base_dn
    DNS_ZONE            = var.dns_zone
    REALM               = var.realm
    NETBIOS             = var.netbios
    jsmith_password     = local.passwords["jsmith"]
    edavis_password     = local.passwords["edavis"]
    rpatel_password     = local.passwords["rpatel"]
    akumar_password     = local.passwords["akumar"]
    shinyproxy_password = random_password.service["shinyproxy"].result
  })
}
