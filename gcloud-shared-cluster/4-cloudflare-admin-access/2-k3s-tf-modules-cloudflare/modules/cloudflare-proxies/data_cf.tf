// Reads the control-plane node's connection details from the
// k3s-cluster-headlamp state (stored in OCI Object Storage, see that
// state's backend.tf) so this state's rendered Ansible inventory can target
// it without needing its own OCI provider/credentials.
//
// This state's own backend (backend.tf) uses Cloudflare R2, authenticated
// via the ambient AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY env vars. Reading
// the *other* state's OCI-hosted bucket needs a *different* credential
// pair, so it's passed explicitly here from var.oci_s3_access_key/
// var.oci_s3_secret_key (TF_VAR_oci_s3_access_key/TF_VAR_oci_s3_secret_key,
// see setenv.sh) rather than relying on the ambient AWS_* vars.
data "terraform_remote_state" "k3s" {
  backend = "s3"

  config = {
    endpoints = { s3 = "https://idow4avylq2l.compat.objectstorage.us-ashburn-1.oci.customer-oci.com" }
    bucket    = "oci-cka-gitops-tfstate"
    key       = "k3s-cluster-headlamp.tfstate"
    region    = "us-ashburn-1"

    access_key = var.oci_s3_access_key
    secret_key = var.oci_s3_secret_key

    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}
