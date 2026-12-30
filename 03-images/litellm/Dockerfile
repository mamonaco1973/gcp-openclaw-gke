# ==============================================================================
# Dockerfile - LiteLLM Proxy
# ------------------------------------------------------------------------------
# The one place in the cluster with Vertex AI access. OpenClaw sessions call
# it like an OpenAI server, so they never hold Google credentials. The model
# list is mounted from a ConfigMap (05-shinyproxy/litellm.tf).
# ==============================================================================

FROM python:3.13-slim

# google-auth gets the pod's own Google token, so there is no key to store.
RUN pip install --no-cache-dir 'litellm[proxy]==1.112.1' google-auth \
 && useradd --system --uid 10001 --create-home litellm

USER 10001
EXPOSE 4000
ENTRYPOINT ["litellm", "--config", "/etc/litellm/config.yaml", "--port", "4000"]
