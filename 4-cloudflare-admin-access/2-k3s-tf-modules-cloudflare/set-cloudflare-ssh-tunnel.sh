#!/usr/bin/env bash
# One-time local setup for the Cloudflare SSH/API tunnel to the k3s control
# plane, mirroring bastion-connect.sh's role for the Bastion path. This
# script never writes anything inside this git repo — it only touches
# ~/.kube/<kubeconfig> (outside the repo) and installs the `cloudflared`
# binary system-wide. Per-session, you still run `cloudflared access tcp`
# yourself in a foreground terminal (same reasoning as bastion-connect.sh:
# a long-lived foreground tunnel process shouldn't be silently backgrounded
# by a sourced setup script).
#
# Usage (from this repo root, after `tofu apply`):
#   ./set-cloudflare-ssh-tunnel.sh [local_port]
#
# local_port defaults to 6446 (see CLUSTER_BASE_ZERO_TRUST_GUIDE.md's
# kubeconfig port convention: 6443 is reserved for the Bastion SSH tunnel).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
cd "$SCRIPT_DIR"

LOCAL_PORT="${1:-6446}"
KUBECONFIG_PATH="${CLOUDFLARE_KUBECONFIG_PATH:-$HOME/.kube/oci-k3s-config}"
NEW_CONTEXT_NAME="${CLOUDFLARE_CONTEXT_NAME:-oci-cloudflare}"

# Safety check: refuse to touch any kubeconfig path that resolves to
# somewhere inside this repo. Kubeconfigs contain live cluster-admin
# credentials and must never be committed — see K3s_COPILOT_DIRECTIONS.md.
case "$(cd "$(dirname "$KUBECONFIG_PATH")" 2>/dev/null && pwd)/$(basename "$KUBECONFIG_PATH")" in
  "$SCRIPT_DIR"*)
    echo "Refusing to write kubeconfig inside the repo ($SCRIPT_DIR): $KUBECONFIG_PATH" >&2
    exit 1
    ;;
esac

source ./setenv.sh >/dev/null

echo "Looking up the Cloudflare Tunnel hostname from tofu output..."
TUNNEL_HOSTNAME=$(tofu output -raw cloudflare_tunnel_hostname) || {
  echo "Failed to read cloudflare_tunnel_hostname. Has this root been applied (tofu apply)?" >&2
  exit 1
}

echo "Installing cloudflared locally (if missing)..."
if ! command -v cloudflared >/dev/null 2>&1; then
  sudo mkdir -p --mode=0755 /usr/share/keyrings
  curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | \
    sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
  echo 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' | \
    sudo tee /etc/apt/sources.list.d/cloudflared.list >/dev/null
  sudo apt-get update && sudo apt-get install -y cloudflared
else
  echo "cloudflared already installed: $(cloudflared --version)"
fi

if [ ! -f "$KUBECONFIG_PATH" ]; then
  echo "Warning: $KUBECONFIG_PATH not found — copy it from the control plane first" >&2
  echo "         (see CLUSTER_BASE_ZERO_TRUST_GUIDE.md, 'Access the Kubernetes API')." >&2
  exit 1
fi

echo "Adding/updating the '$NEW_CONTEXT_NAME' cluster+context in $KUBECONFIG_PATH (backup made first)..."
python3 - "$KUBECONFIG_PATH" "$NEW_CONTEXT_NAME" "$LOCAL_PORT" <<'PYEOF'
import shutil
import sys
import time

import yaml

path, new_name, local_port = sys.argv[1], sys.argv[2], sys.argv[3]

backup = f"{path}.bak.{int(time.time())}"
shutil.copy2(path, backup)
print(f"Backup written to {backup}")

with open(path) as f:
    cfg = yaml.safe_load(f)

clusters = cfg.get("clusters") or []
contexts = cfg.get("contexts") or []
if not clusters or not contexts:
    print("No existing cluster/context found to clone from — add one manually first.", file=sys.stderr)
    sys.exit(1)

base_cluster = clusters[0]
base_context = contexts[0]

new_cluster = {
    "name": new_name,
    "cluster": dict(base_cluster["cluster"]),
}
new_cluster["cluster"]["server"] = f"https://127.0.0.1:{local_port}"

new_context = {
    "name": new_name,
    "context": dict(base_context["context"]),
}
new_context["context"]["cluster"] = new_name

clusters = [c for c in clusters if c["name"] != new_name] + [new_cluster]
contexts = [c for c in contexts if c["name"] != new_name] + [new_context]
cfg["clusters"] = clusters
cfg["contexts"] = contexts

with open(path, "w") as f:
    yaml.safe_dump(cfg, f, default_flow_style=False)

print(f"'{new_name}' cluster+context now points at https://127.0.0.1:{local_port}")
PYEOF

echo ""
echo "Setup complete. Every session, run this in a dedicated foreground terminal:"
echo ""
echo "  cloudflared access login https://${TUNNEL_HOSTNAME}   # only if not already authenticated"
echo "  cloudflared access tcp --hostname ${TUNNEL_HOSTNAME} --url 127.0.0.1:${LOCAL_PORT}"
echo ""
echo "Then in another terminal:"
echo ""
echo "  export KUBECONFIG=${KUBECONFIG_PATH}"
echo "  kubectl config use-context ${NEW_CONTEXT_NAME}"
echo "  kubectl get nodes -o wide"
