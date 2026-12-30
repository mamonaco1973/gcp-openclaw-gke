# gcp-openclaw-gke

OpenClaw as a ShinyProxy app on GKE, a port of azure-openclaw-aks. One private
agent pod per AD user, in the browser. Default model Gemini 3.5 Flash. Two more
tiles share the home folder: Web Pages (Apache, directory listing first) and VS
Code.

## Layout

- `gemini-config.sh`: the model list, the default and the zone
- `apply.sh`, `validate.sh`, `destroy.sh`, `check_env.sh`
- `get_password.sh`: the application URL and every login
- `01-directory`, `02-storage`, `03-images`, `04-gke`, `05-shinyproxy`
- `03-images/openclaw/`: the session image; `common/` is shared with VS Code

## Things to know

- The session image must not keep anything needed under `/home`: the file share
  is mounted over it.
- Chats are SQLite in WAL mode and can't live on the file share.
  `session-state.py` copies them to `~/.local/share/openclaw/state.tar.gz` and
  restores them.
- OpenClaw refuses to start if restored folders are open to group or others.
- OpenClaw opens its WebSocket without the final slash; `session.js`, added by
  nginx, puts it back.
- `MODELS_B64` is base64 because it passes through YAML and pod settings intact.
- `reasoning_effort: disable` in `litellm.tf` must stay. Without it, Gemini 3
  fails on the second tool call. `validate.sh` makes three in a row to check.
- LiteLLM's permission is tied to the name `openclaw/litellm` (namespace and
  service account), in `04-gke/vertex.tf`.
- Dataplane V2 enforces the network policies. An `ip_block` never matches a pod,
  so every pod a session may reach is named. It does match the nodes (AKS's
  Cilium doesn't), so the node and Filestore ranges are excluded.
- Cluster DNS must stay kube-dns without the node cache. The alternatives answer
  on 169.254 addresses, which the session policy blocks.
- The load balancer is built by GKE from the Ingress, not by Terraform. Its
  address and certificate are Terraform's (`04-gke/gateway.tf`).
- `destroy.sh` must remove ShinyProxy and the sessions before Terraform, or the
  file share claim never deletes.

## House rules

- Comments are at most 80 characters wide and explain why, not what.
- Every script uses `set -euo pipefail` and is safe to rerun.
- Names carry an `openclaw` marker; the leftover check depends on it.
- No sudo and no Google credentials in sessions. No personal email addresses.
