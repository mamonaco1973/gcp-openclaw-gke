#!/bin/bash
# ==============================================================================
# destroy.sh - tear the lab down, then check nothing is left
# ==============================================================================

set -euo pipefail

cd "$(dirname "$0")"
./check_env.sh > /dev/null

CLUSTER="openclaw-gke"
NS="openclaw"

source ./gemini-config.sh
gemini_export_tf_vars

# Cut a silent request short and ask again, rather than wait on it.
gcloud_retry() {
  local try
  for try in 1 2 3 4 5; do
    timeout 60 gcloud "$@" && return 0
    echo "NOTE: Google Cloud did not answer (try ${try} of 5)." >&2
    sleep 5
  done
  return 1
}

# ==============================================================================
# SESSIONS AND APPS
# While a pod mounts the file share, Kubernetes won't delete the claim and
# Terraform waits on it forever. So ShinyProxy goes first, then its sessions.
# ==============================================================================
# A list, not a lookup: a failed lookup would pass for "no cluster".
found=$(gcloud_retry container clusters list --filter="name=${CLUSTER}" \
  --format='value(name)')
if [[ -n "${found}" ]]; then
  echo "NOTE: Stopping ShinyProxy and removing session pods..."
  KUBECONFIG=$(mktemp)
  export KUBECONFIG
  trap 'rm -f "${KUBECONFIG}"' EXIT
  gcloud_retry container clusters get-credentials "${CLUSTER}" \
    --zone "${GCP_ZONE}" > /dev/null
  kubectl -n "${NS}" delete deployment shinyproxy \
    --ignore-not-found --wait=true --timeout=180s
  kubectl -n "${NS}" delete pod -l openanalytics.eu/sp-proxied-app=true \
    --ignore-not-found --wait=true --timeout=300s

  echo "NOTE: Destroying 05-shinyproxy..."
  terraform -chdir=05-shinyproxy init
  terraform -chdir=05-shinyproxy destroy -auto-approve
else
  echo "NOTE: Cluster ${CLUSTER} not found; skipping 05-shinyproxy."
fi

# ==============================================================================
# EVERYTHING ELSE
# ==============================================================================
for phase in 04-gke 03-images 02-storage 01-directory; do
  echo "NOTE: Destroying ${phase}..."
  terraform -chdir="${phase}" init
  terraform -chdir="${phase}" destroy -auto-approve
done

# ==============================================================================
# LEFTOVERS
# Asks Google Cloud, not Terraform. Fails if it can't be asked: no answer must
# not look like "nothing left".
#
# GKE builds the load balancer and the session servers itself, so Terraform
# would not notice if one stayed behind.
# ==============================================================================
MINE='name~openclaw-gke OR name~mini-ad-dc-openclaw OR name~openclaw-shinyproxy'
MINE="${MINE} OR name~openclaw-forward-zone"

# mine KIND... : names of that kind that belong to the lab
mine() {
  local out
  out=$(gcloud_retry "$@" list --filter="${MINE}" --format='value(name)' \
    2> /dev/null) || out="could not ask Google Cloud"
  [[ -z "${out}" ]] || echo "$*: ${out//$'\n'/ }"
}

# All at once; one at a time takes most of a minute.
leftovers() {
  mine container clusters &
  mine filestore instances &
  mine secrets &
  mine artifacts repositories &
  mine dns managed-zones &
  mine iam service-accounts &
  local kind
  for kind in instances disks addresses forwarding-rules backend-services \
      url-maps target-https-proxies target-http-proxies health-checks \
      network-endpoint-groups ssl-certificates ssl-policies routers networks; do
    mine compute "${kind}" &
  done
  wait
}

echo "NOTE: Checking for anything the lab left behind."
left=""
for _ in $(seq 1 6); do
  left=$(leftovers)
  [[ -z "${left}" ]] && break
  sleep 15
done

if [[ -n "${left}" ]]; then
  echo "ERROR: Still present: ${left}" >&2
  exit 1
fi
echo "NOTE: Nothing left in Google Cloud. Teardown complete."
