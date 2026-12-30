#!/usr/bin/env bash
# ==============================================================================
# gemini-config.sh - which Vertex AI models OpenClaw is offered
# ------------------------------------------------------------------------------
# The one place to edit that list. apply.sh and check_env.sh source this file
# and hand it to Terraform, so LiteLLM, the OpenClaw model picker and the
# pre-flight check all describe the same models.
#
# A model Google lists can still refuse a project or a location, so
# check_env.sh calls every entry once before anything is built. To see what
# this project can use, run ./probe_vertex.py.
#
# These are the models gcp-openclaw serves. Gemini 3.8 Flash is left out: it
# ignores the setting in 05-shinyproxy/litellm.tf that keeps tool calls working.
#
# Format:
#   "<alias>|<model>|<display name>"
#
#   alias     what OpenClaw stores. Keep it stable when the model changes.
#   display   what people see in the model picker
# ==============================================================================

GEMINI_MODELS=(
  "gemini-primary|gemini-3.5-flash|Gemini 3.5 Flash"
  "gemini-fast|gemini-3.5-flash-lite|Gemini 3.5 Flash-Lite"
  "gemini-lite|gemini-3.1-flash-lite|Gemini 3.1 Flash-Lite"
)

# The model agents start with. Must be one of the aliases above.
GEMINI_PRIMARY="gemini-primary"

# Where the models are called. Not the lab's region: "global" has them all.
export VERTEX_LOCATION="${VERTEX_LOCATION:-global}"

# Zone for the whole lab. Its region follows from it.
export GCP_ZONE="${GCP_ZONE:-us-central1-a}"

# ==============================================================================
# HELPERS
# ==============================================================================

# JSON array of model objects, for TF_VAR_models.
gemini_models_json() {
  local entry alias model display
  for entry in "${GEMINI_MODELS[@]}"; do
    IFS='|' read -r alias model display <<< "${entry}"
    jq -n --arg alias "${alias}" --arg model "${model}" \
      --arg display "${display}" \
      '{alias: $alias, model: $model, display: $display}'
  done | jq -s '.'
}

gemini_model_ids() {
  printf '%s\n' "${GEMINI_MODELS[@]}" | cut -d'|' -f2
}

gemini_model_aliases() {
  printf '%s\n' "${GEMINI_MODELS[@]}" | cut -d'|' -f1
}

# Hand the list to Terraform.
gemini_export_tf_vars() {
  TF_VAR_models="$(gemini_models_json)"
  TF_VAR_primary_alias="${GEMINI_PRIMARY}"
  TF_VAR_vertex_location="${VERTEX_LOCATION}"
  TF_VAR_zone="${GCP_ZONE}"
  export TF_VAR_models TF_VAR_primary_alias TF_VAR_vertex_location TF_VAR_zone
}
