#!/usr/bin/env bash
export TF_VAR_project_id="${TF_VAR_project_id:-cranoak-share-platform}"
export TF_VAR_private_key_path="${TF_VAR_private_key_path:-$HOME/.ssh/id_ed25519}"

# TF_VAR_cloudflare_api_token and TF_VAR_llm_api_key are NOT set here -
# source them from ~/.cloudflared/gcloud-tunnels.sh (same file
# 4-cloudflare-admin-access uses for TF_VAR_cloudflare_api_token; add
# TF_VAR_llm_api_key as a new export there).

printf 'Project: %s\nSSH user: %s\nSSH key: %s\n' \
 "$TF_VAR_project_id" "${TF_VAR_ssh_user:-rocky}" "$TF_VAR_private_key_path"
