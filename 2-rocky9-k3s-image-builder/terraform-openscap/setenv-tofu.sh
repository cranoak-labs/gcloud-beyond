#!/usr/bin/env bash

# This could be simplified, but the current form serves as documentation for
# different ways to set and override environment variables.

# Source this file before planning or applying the scan stack.
export PROJECT_ID=cranoak-share-platform
export CLOUDSDK_CORE_PROJECT=$PROJECT_ID
export TF_VAR_project_id=${PROJECT_ID}

gcloud config get-value project
# Used project_id if set, if not it sets it.  
# NOTICE uses Terraform variable syntax
export TF_VAR_project_id="${TF_VAR_project_id:-${PROJECT_ID}}"
export TF_VAR_public_key_path="${TF_VAR_public_key_path:-$HOME/.ssh/id_ed25519.pub}"
export TF_VAR_private_key_path="${TF_VAR_private_key_path:-$HOME/.ssh/id_ed25519}"

if [[ -z "${TF_VAR_my_ip:-}" ]]; then
 if ! operator_ip="$(curl -4 -fsS --max-time 10 https://ifconfig.me/ip)" ||
   [[ ! "$operator_ip" =~ ^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])$ ]]; then
   printf '%s\n' 'Could not detect a public IPv4 address. Set TF_VAR_my_ip to your public IPv4 address with /32.' >&2
   unset operator_ip
   return 1
 fi

 export TF_VAR_my_ip="${operator_ip}/32"
 unset operator_ip
fi

printf 'Project: %s\nSSH user: %s\nSSH key: %s\n' \
 "$TF_VAR_project_id" "${TF_VAR_ssh_user:-rocky}" "$TF_VAR_public_key_path"

### SIMPLE FOR ALL TF_VARs
env|grep TF_VAR