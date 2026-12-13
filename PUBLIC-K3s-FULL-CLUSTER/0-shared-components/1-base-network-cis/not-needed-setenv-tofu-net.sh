#!/usr/bin/env bash
# Usage from the repository root: source tofu/1-base-network-and-compute/setenv-tofu.sh

# to get output
#export TF_VAR_enable_compute=true

echo "TF_VAR_enable_compute is set to ${TF_VAR_enable_compute}"
echo "this setting turns on/off compute resources"

export TF_INPUT=0

# if [[ -z "${TF_VAR_project_id:-}" ]]; then
#   if ! TF_VAR_project_id="$(gcloud config get-value project)"; then
#     return 1
#   fi
# fi

# if [[ -z "$TF_VAR_project_id" || "$TF_VAR_project_id" == "(unset)" ]]; then
#   printf '%s\n' 'Set a gcloud project or export TF_VAR_project_id before sourcing this script.' >&2
#   return 1
# fi

#export TF_VAR_project_id=cranoaklabs-org-ckad-trial300
# export TF_VAR_project_id

if [[ -n "${TF_VAR_public_key_path:-}" && -z "${TF_VAR_my_ip:-}" ]]; then
  if ! _tofu_operator_ip="$(curl -4 -fsS --max-time 10 https://ifconfig.me/ip)" ||
    [[ ! "$_tofu_operator_ip" =~ ^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])$ ]]; then
    printf '%s\n' 'Could not detect a public IPv4 address. Set TF_VAR_my_ip to your public IPv4 address with /32.' >&2
    unset _tofu_operator_ip
    return 1
  fi

  export TF_VAR_my_ip="${_tofu_operator_ip}/32"
  unset _tofu_operator_ip
fi

operator_ip=$(curl -4 -fsS --max-time 10 https://ifconfig.me/ip) || return 1
export TF_VAR_my_ip="${operator_ip}/32"
export TF_VAR_public_key_path="$HOME/.ssh/id_ed25519.pub"
