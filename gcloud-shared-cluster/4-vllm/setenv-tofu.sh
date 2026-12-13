#!/usr/bin/env bash
export TF_VAR_project_id="${TF_VAR_project_id:-cranoak-share-platform}"
export TF_VAR_private_key_path="${TF_VAR_private_key_path:-$HOME/.ssh/id_ed25519}"

printf 'Project: %s\nSSH user: %s\nSSH key: %s\n' \
 "$TF_VAR_project_id" "${TF_VAR_ssh_user:-rocky}" "$TF_VAR_private_key_path"
