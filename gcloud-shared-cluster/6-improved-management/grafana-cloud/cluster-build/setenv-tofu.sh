#!/usr/bin/env bash
export TF_VAR_project_id="${TF_VAR_project_id:-cranoak-share-platform}"
export TF_VAR_private_key_path="${TF_VAR_private_key_path:-$HOME/.ssh/id_ed25519}"

# TF_VAR_grafana_cloud_access_policy_token is NOT set here - source it
# from ~/.cloudflared/gcloud-tunnels.sh (same file 4-cloudflare-admin-access
# uses for TF_VAR_cloudflare_api_token; add TF_VAR_grafana_cloud_access_policy_token
# as a new export there). TF_VAR_grafana_cloud_org_slug,
# TF_VAR_grafana_cloud_stack_slug and TF_VAR_grafana_cloud_region aren't
# secrets but also have no sensible repo-wide default - set them from
# your own Grafana Cloud account details before running tofu plan/apply.

printf 'Project: %s\nSSH user: %s\nSSH key: %s\n' \
 "$TF_VAR_project_id" "${TF_VAR_ssh_user:-rocky}" "$TF_VAR_private_key_path"
