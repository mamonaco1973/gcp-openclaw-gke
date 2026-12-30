#!/bin/bash
# ==============================================================================
# check_env.sh - confirm the tools, the Google Cloud login and the models
# ------------------------------------------------------------------------------
# Google Cloud: a service account key in credentials.json, which Terraform reads
# too. The account needs the Owner role: the lab gives roles to its own
# identities.
# ==============================================================================

set -euo pipefail

cd "$(dirname "$0")"

echo "NOTE: Checking for the required commands."
for cmd in gcloud gke-gcloud-auth-plugin terraform jq docker kubectl python3 \
           curl; do
  if ! command -v "${cmd}" > /dev/null 2>&1; then
    echo "ERROR: Required command not found: ${cmd}" >&2
    [[ "${cmd}" == gke-* ]] && echo "ERROR: kubectl needs it to sign in to" \
      "GKE. The README says how to install it." >&2
    exit 1
  fi
done

docker info > /dev/null 2>&1 || {
  echo "ERROR: Can't reach Docker. Start it, or add this user to the docker" \
       "group." >&2
  exit 1
}
echo "NOTE: All required commands are available, and Docker is running."

if [[ ! -f credentials.json ]]; then
  echo "ERROR: credentials.json not found. Save a service account key there." >&2
  exit 1
fi

gcloud auth activate-service-account --key-file=credentials.json --quiet \
  > /dev/null 2>&1 || {
  echo "ERROR: Google Cloud login failed. Check credentials.json." >&2
  exit 1
}
gcloud config set project "$(jq -r .project_id credentials.json)" --quiet \
  > /dev/null 2>&1
echo "NOTE: Signed in to Google Cloud."

# A new project has most of these switched off.
echo "NOTE: Enabling the Google Cloud services the lab uses."
gcloud services enable --quiet aiplatform.googleapis.com \
  artifactregistry.googleapis.com cloudresourcemanager.googleapis.com \
  compute.googleapis.com container.googleapis.com dns.googleapis.com \
  file.googleapis.com iam.googleapis.com secretmanager.googleapis.com

# ==============================================================================
# MODELS
# A model in Google's list can still refuse this project. Better to find out
# now than after the build.
# ==============================================================================

source ./gemini-config.sh

if ! gemini_model_aliases | grep -qxF "${GEMINI_PRIMARY}"; then
  echo "ERROR: GEMINI_PRIMARY is '${GEMINI_PRIMARY}', which is not in" \
       "GEMINI_MODELS." >&2
  exit 1
fi

echo "NOTE: Calling each model once."
failed=0
for model in $(gemini_model_ids); do
  if result=$(python3 ./probe_vertex.py --check "${model}" \
      --location "${VERTEX_LOCATION}" 2>&1); then
    echo "NOTE: ${result}"
  else
    echo "ERROR: ${result}" >&2
    failed=1
  fi
done

if [[ "${failed}" -ne 0 ]]; then
  echo "ERROR: Run ./probe_vertex.py to see what this project can use, then" \
       "update gemini-config.sh." >&2
  exit 1
fi
echo "NOTE: Every model in gemini-config.sh answers."
