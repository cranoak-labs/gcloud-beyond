# Remote state backend: Cloudflare R2 via its S3-compatible API.
# See create_tofu_state.sh for how the bucket is created, and setenv.sh for
# how AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY get set from your R2 API token
# (never stored in this repo).
#
# Backend blocks cannot reference variables, so the non-secret values below
# (endpoint/bucket/region) are literal. Only the access key/secret key are
# sensitive, and those come from the ambient AWS_* environment variables.
#
# `endpoints = { s3 = ... }` (not the deprecated singular `endpoint`) and
# `skip_s3_checksum` follow Cloudflare's and OpenTofu's own current docs for
# R2 as an S3-compatible backend:
# https://developers.cloudflare.com/terraform/advanced-topics/remote-backend/
# https://opentofu.org/docs/language/settings/backends/s3/
terraform {
  backend "s3" {
    endpoints = { s3 = "https://226e5c61deaf1e71c1802bb1c8b5c5ce.r2.cloudflarestorage.com" }
    bucket    = "oci-cka-gitops-tfstate"
    key       = "cloudflare-proxies.tfstate"
    region    = "auto"

    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
    use_lockfile                = true
  }
}

