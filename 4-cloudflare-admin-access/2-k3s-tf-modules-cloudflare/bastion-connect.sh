#!/usr/bin/env bash
# Creates a fresh OCI Bastion Managed SSH session to the k3s control-plane,
# and patches ansible/inventory.ini's ansible_ssh_common_args so both
# Ansible and manual ssh tunnel through it. This is the preferred access
# path (see REDESIGN_DIRECTIONS.md); direct SSH via the public IP still
# works as a fallback (see CLUSTER_BASE_ZERO_TRUST_GUIDE.md).
#
# Usage (from PUBLIC_RELEASE root):
#   source ./bastion-connect.sh
#
# Sessions expire (default 30m, max 3h) — re-source this script to refresh.
# Also re-source after any `tofu apply` that touches
# module.cluster.local_file.ansible_inventory (e.g. a cluster rebuild),
# since that regenerates inventory.ini from the static template (private
# IP, no ProxyCommand) — ephemeral session state can't live in tofu state.
# Safe to re-run: each run creates a new session and re-patches the inventory.

_bastion_connect() {
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
  cd "$script_dir" || return 1

  source ./setenv.sh >/dev/null

  local session_ttl="${BASTION_SESSION_TTL:-1800}"
  local ssh_private_key="${BASTION_SSH_PRIVATE_KEY:-$HOME/.ssh/id_ed25519}"
  local ssh_public_key="${BASTION_SSH_PUBLIC_KEY:-$HOME/.ssh/id_ed25519.pub}"
  local target_os_user="${BASTION_TARGET_OS_USER:-ubuntu}"

  echo "Looking up bastion_id / instance id / private ip from tofu state and outputs..." >&2
  local bastion_id instance_id private_ip
  bastion_id=$(tofu output -raw bastion_id) || {
    echo "Failed to read bastion_id. Has this root been applied (tofu apply)?" >&2
    return 1
  }
  instance_id=$(tofu state show module.cluster.oci_core_instance.control_plane | \
    sed -n 's/^[[:space:]]*id[[:space:]]*=[[:space:]]*"\{0,1\}\(ocid1\.instance\.[^"]*\)"\{0,1\}$/\1/p')
  private_ip=$(tofu output -json control_plane_private_ips | jq -r '.[0]')

  echo "Creating Managed SSH session (ttl=${session_ttl}s)..." >&2
  local session_json session_state
  session_json=$(oci bastion session create-managed-ssh \
    --bastion-id "$bastion_id" \
    --display-name "cluster-admin-$(date +%s)" \
    --key-type PUB \
    --ssh-public-key-file "$ssh_public_key" \
    --target-resource-id "$instance_id" \
    --target-os-username "$target_os_user" \
    --target-private-ip "$private_ip" \
    --target-port 22 \
    --session-ttl "$session_ttl" \
    --wait-for-state SUCCEEDED --wait-for-state FAILED)

  session_state=$(echo "$session_json" | jq -r '.data.status')
  if [ "$session_state" != "SUCCEEDED" ]; then
    echo "Bastion session creation failed:" >&2
    echo "$session_json" >&2
    return 1
  fi

  local session_id region proxy_cmd
  session_id=$(echo "$session_json" | jq -r '.data.resources[0].identifier')
  region="${TF_VAR_region:-us-ashburn-1}"
  proxy_cmd="ssh -i ${ssh_private_key} -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -W %h:%p -p 22 ${session_id}@host.bastion.${region}.oci.oraclecloud.com"

  echo "Patching ansible/inventory.ini with the new session ProxyCommand..." >&2
  python3 - "$proxy_cmd" <<'PYEOF'
import re
import sys

proxy_cmd = sys.argv[1]
path = "ansible/inventory.ini"
with open(path) as f:
    content = f.read()
new_args = (
    "-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "
    f'-o ProxyCommand="{proxy_cmd}"'
)
content = re.sub(r"ansible_ssh_common_args='[^']*'", f"ansible_ssh_common_args='{new_args}'", content)
with open(path, "w") as f:
    f.write(content)
PYEOF

  export CONTROLPLANE_IP="$private_ip"
  export BASTION_SESSION_ID="$session_id"
  export BASTION_PROXY_COMMAND="$proxy_cmd"

  echo "" >&2
  echo "Session ready (expires in ${session_ttl}s): $session_id" >&2
  echo "ansible/inventory.ini now routes ansible_host=$private_ip through this session." >&2
  echo "" >&2
  echo "Manual SSH:" >&2
  echo "  ssh -i $ssh_private_key -o ProxyCommand=\"$proxy_cmd\" ${target_os_user}@${private_ip}" >&2
}

_bastion_connect
unset -f _bastion_connect
