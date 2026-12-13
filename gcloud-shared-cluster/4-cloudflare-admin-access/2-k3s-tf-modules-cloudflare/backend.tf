# Remote state backend: OCI Object Storage via its S3-compatible API.
# See create_tofu_state.sh for how the bucket + Customer Secret Key were
# created, and setenv.sh for how AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY get
# set from that key (never stored in this repo).
#
# This is the single root for the whole stack (network + cluster), so there
# is exactly one state/key here — see main.tf for why that's the right
# trade-off once both are composed in one root. Backend blocks cannot
# reference variables, so the non-secret values below (namespace/region/
# bucket) are literal. Only the access key/secret key are sensitive, and
# those come from the ambient AWS_* environment variables that the "s3"
# backend's credential chain picks up automatically.
terraform {
  backend "s3" {
    endpoints = { s3 = "https://idow4avylq2l.compat.objectstorage.us-ashburn-1.oci.customer-oci.com" }
    bucket    = "oci-cka-gitops-tfstate"
    key       = "platform"
    region    = "us-ashburn-1"

    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
    use_lockfile                = true
  }
}
