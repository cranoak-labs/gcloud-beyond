#!/usr/bin/env bash
## Exports credentials needed for this state's own Cloudflare R2 backend
## (ambient AWS_* vars, see backend.tf) and for reading the
## k3s-cluster-headlamp remote state stored in OCI Object Storage
## (TF_VAR_oci_s3_* vars, see data_cf.tf). Nothing here is written to the
## repo; both source files live outside it.
##
## OCI credentials are NOT needed to run this state - only Cloudflare
## credentials, plus the OCI Customer Secret Key used solely to read the
## other state's remote-state file.

R2_CREDS_FILE="$HOME/.cloudflared/dave-terraform-token.sh"
if [ -f "$R2_CREDS_FILE" ]; then
  # Extracted with grep instead of `source`: that file ends with a live
  # curl command and has a typo'd `exort` line, so sourcing it directly
  # would both fail to set the secret and execute an unwanted API call.
  export AWS_ACCESS_KEY_ID=$(grep -oP "Access_Key_ID='?\K[^'\"]+" "$R2_CREDS_FILE")
  export AWS_SECRET_ACCESS_KEY=$(grep -oP "Secret_Access_Key='?\K[^'\"]+" "$R2_CREDS_FILE")
  export TF_VAR_cloudflare_api_token=$(grep -oP "TF_VAR_cloudflare_api_token='?\K[^'\"]+" "$R2_CREDS_FILE")
  echo "Exported AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY/TF_VAR_cloudflare_api_token from $R2_CREDS_FILE"
else
  echo "Warning: $R2_CREDS_FILE not found; Cloudflare R2/API token vars not set." >&2
fi

OCI_TFSTATE_CREDS="$HOME/.oci/oci-tfstate-s3-creds.sh"
if [ -f "$OCI_TFSTATE_CREDS" ]; then
  source "$OCI_TFSTATE_CREDS"
  export TF_VAR_oci_s3_access_key="$OCI_TFSTATE_ACCESS_KEY"
  export TF_VAR_oci_s3_secret_key="$OCI_TFSTATE_SECRET_KEY"
  echo "Exported TF_VAR_oci_s3_access_key/TF_VAR_oci_s3_secret_key from $OCI_TFSTATE_CREDS"
else
  echo "Warning: $OCI_TFSTATE_CREDS not found. Run ../k3s-cluster-headlamp/create_tofu_state.sh first." >&2
fi

env | grep -E '^(AWS_|TF_VAR_)'

###############################################
# Workaround for a known Go/Cloudflare TLS bug (see https://tldr.fail/):
# Go 1.24+ binaries (including tofu) send a larger post-quantum TLS
# ClientHello by default, which some R2 edge nodes fail to handshake
# against ("tls: handshake failure" after exhausting retries). Disabling
# the post-quantum key share avoids it. Only affects this shell/tofu.
###############################################
export GODEBUG="${GODEBUG:+${GODEBUG},}tlskyber=0,tlsmlkem=0"
echo "Exported GODEBUG=$GODEBUG (disables post-quantum TLS key share for tofu/R2)"
