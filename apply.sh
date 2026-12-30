#!/bin/bash
# ==============================================================================
# apply.sh - build the OpenClaw on GKE lab
# ------------------------------------------------------------------------------
#   1. 01-directory   network, passwords and the mini-AD domain controller
#   2. 02-storage     Filestore share, for home folders and shared data
#   3. 03-images      Artifact Registry, then build and push the five images
#   4. 04-gke         GKE cluster, permission to call Gemini, HTTPS address
#   5. 05-shinyproxy  LiteLLM, ShinyProxy, load balancer and the rest
#
# Safe to rerun. The models come from gemini-config.sh.
# ==============================================================================

set -euo pipefail

cd "$(dirname "$0")"

./check_env.sh

source ./gemini-config.sh
gemini_export_tf_vars

# ==============================================================================
# 1 TO 3: DIRECTORY, STORAGE AND REGISTRY
# ==============================================================================
for phase in 01-directory 02-storage 03-images; do
  echo "NOTE: Building ${phase}..."
  terraform -chdir="${phase}" init
  terraform -chdir="${phase}" apply -auto-approve
done

# ==============================================================================
# IMAGES
# One tag for all five: a hash of everything that goes into them. Unchanged
# files give the same tag, and a rerun leaves the cluster alone.
# ==============================================================================
cd 03-images

registry=$(terraform output -raw registry)
image_tag=$(find common openclaw vscode web shinyproxy litellm -type f -print0 \
  | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-12)
echo "NOTE: Image tag: ${image_tag}"

gcloud auth print-access-token | docker login -u oauth2accesstoken \
  --password-stdin "https://$(terraform output -raw registry_host)"

# build NAME DOCKERFILE CONTEXT
build() {
  echo "NOTE: Building the ${1} image..."
  docker build --platform linux/amd64 -f "$2" \
    -t "${registry}/openclaw-${1}:${image_tag}" "$3"
  docker push "${registry}/openclaw-${1}:${image_tag}"
}

build session    openclaw/Dockerfile   .
build vscode     vscode/Dockerfile     .
build web        web/Dockerfile        .
build shinyproxy shinyproxy/Dockerfile shinyproxy
build litellm    litellm/Dockerfile    litellm

cd ..

# ==============================================================================
# 4 AND 5: CLUSTER AND APPS
# ==============================================================================
echo "NOTE: Building 04-gke..."
terraform -chdir=04-gke init
terraform -chdir=04-gke apply -auto-approve

gcloud container clusters get-credentials openclaw-gke \
  --zone "${GCP_ZONE}" > /dev/null
echo "NOTE: kubectl now points at the openclaw-gke cluster."

echo "NOTE: Building 05-shinyproxy..."
terraform -chdir=05-shinyproxy init
terraform -chdir=05-shinyproxy apply -auto-approve \
  -var "image_tag=${image_tag}"

echo ""
./validate.sh
