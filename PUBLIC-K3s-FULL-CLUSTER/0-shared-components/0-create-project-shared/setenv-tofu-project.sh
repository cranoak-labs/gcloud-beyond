#!/usr/bin/env bash
# Usage from the repository root: source trial300/tofu/0-project/setenv-tofu-project.sh
#
# Detects an organization and an open billing account so `tofu apply` in
# 0-project can run without prompts. Export TF_VAR_org_id and/or
# TF_VAR_billing_account yourself first if you have more than one and the
# detected default is not the one you want.

export TF_INPUT=0

if [[ -z "${TF_VAR_org_id:-}" && -z "${TF_VAR_folder_id:-}" ]]; then
  if ! TF_VAR_org_id="$(gcloud organizations list --format='value(ID)' --limit=1)"; then
    return 1
  fi
fi
[[ -n "${TF_VAR_org_id:-}" ]] && export TF_VAR_org_id

if [[ -z "${TF_VAR_billing_account:-}" ]]; then
  if ! TF_VAR_billing_account="$(gcloud billing accounts list --filter='open=true' --format='value(ACCOUNT_ID)' --limit=1)"; then
    return 1
  fi
fi
export TF_VAR_billing_account

if [[ ( -z "${TF_VAR_org_id:-}" && -z "${TF_VAR_folder_id:-}" ) || -z "$TF_VAR_billing_account" ]]; then
  printf '%s\n' 'Could not detect an organization/folder or an open billing account. Export TF_VAR_org_id (or TF_VAR_folder_id) and TF_VAR_billing_account before sourcing this script.' >&2
  return 1
fi

echo "TF_VAR_org_id is set to ${TF_VAR_org_id:-<unset, using TF_VAR_folder_id>}"
echo "TF_VAR_billing_account is set to ${TF_VAR_billing_account}"
