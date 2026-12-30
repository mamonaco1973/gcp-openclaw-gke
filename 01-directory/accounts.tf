# ==============================================================================
# accounts.tf - lab passwords, kept in Secret Manager
# ------------------------------------------------------------------------------
# Users get a word and a number, easy to type in a demo. The accounts nobody
# types get random ones.
# ==============================================================================

locals {
  word_users = toset(["jsmith", "edavis", "rpatel", "akumar"])

  memorable_words = [
    "bright", "simple", "orange", "window", "little", "people", "friend",
    "yellow", "animal", "family", "circle", "moment", "summer", "button",
    "planet", "rocket", "silver", "forest", "stream", "butter", "castle",
    "wonder", "gentle", "driver", "coffee"
  ]

  passwords = {
    for user in local.word_users :
    user => format("%s-%d", random_shuffle.word[user].result[0],
    random_integer.num[user].result)
  }

  logins = merge(
    { for user in local.word_users : user => {
      username = "${var.netbios}\\${user}"
      password = local.passwords[user]
    } },
    {
      admin = {
        username = "${var.netbios}\\Admin"
        password = random_password.service["admin"].result
      }
      shinyproxy = {
        username = "CN=ShinyProxy Service,${var.user_base_dn}"
        password = random_password.service["shinyproxy"].result
      }
    }
  )
}

resource "random_shuffle" "word" {
  for_each     = local.word_users
  input        = local.memorable_words
  result_count = 1
}

resource "random_integer" "num" {
  for_each = local.word_users
  min      = 100000
  max      = 999999
}

# admin is the domain admin, and shinyproxy looks users up over LDAP.
resource "random_password" "service" {
  for_each         = toset(["admin", "shinyproxy"])
  length           = 24
  override_special = "_."
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
  min_special      = 1
}

resource "google_secret_manager_secret" "login" {
  for_each = toset(concat(tolist(local.word_users), ["admin", "shinyproxy"]))

  secret_id = "openclaw-gke-${each.key}"

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_version" "login" {
  for_each = google_secret_manager_secret.login

  secret      = each.value.id
  secret_data = jsonencode(local.logins[each.key])
}
