#!/usr/bin/env bash
# Creates the Cloudflare R2 bucket used by the OpenTofu "s3" backend for
# this state's remote state (see backend.tf).
#
# PREREQUISITE: R2 must be activated on your Cloudflare account first
# (Dashboard -> R2 -> Enable R2, free tier is fine). Until it's activated,
# requests to <account_id>.r2.cloudflarestorage.com can fail at the
# connection/TLS level in ways that look identical to network/firewall
# problems or the unrelated Go TLS post-quantum handshake bug (see
# setenv.sh) - if you hit odd SSL/connection errors here, check this first.
#
# Run this once per account, after `source setenv.sh` (needs
# AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY from your R2 API token).
#
# NOTE: this must be run from a machine that can reach
# *.r2.cloudflarestorage.com. Some sandboxed/restricted dev environments
# block that endpoint even though general Cloudflare API access works.
#
# Safe to re-run: skips bucket creation if it already exists.

#set -euo pipefail

BUCKET_NAME="${TOFU_STATE_BUCKET:-oci-cka-gitops-tfstate}"
ENDPOINT="${TOFU_STATE_R2_ENDPOINT:-https://226e5c61deaf1e71c1802bb1c8b5c5ce.r2.cloudflarestorage.com}"

: "${AWS_ACCESS_KEY_ID:?Run 'source setenv.sh' first}"
: "${AWS_SECRET_ACCESS_KEY:?Run 'source setenv.sh' first}"

echo "Checking for existing R2 bucket '$BUCKET_NAME'..."
if aws s3api head-bucket --bucket "$BUCKET_NAME" --endpoint-url "$ENDPOINT" --region auto >/dev/null 2>&1; then
  echo "Bucket '$BUCKET_NAME' already exists, skipping creation."
else
  echo "Creating R2 bucket '$BUCKET_NAME'..."
  aws s3api create-bucket --bucket "$BUCKET_NAME" --endpoint-url "$ENDPOINT" --region auto >/dev/null
  echo "Bucket created."
fi

echo "Done. Run 'tofu init' (or 'tofu init -migrate-state' if this state" \
     "already has local state) to start using the s3 backend."
