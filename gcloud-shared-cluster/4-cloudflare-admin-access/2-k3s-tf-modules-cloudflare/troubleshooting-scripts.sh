cd /home/david/git/cranoaklabs/cloudflare-internal/1-fastapi-openboa-postgres-k3s/2-k3s-tf-modules-cloudflare
if [ -f "$HOME/.oci/oci-tfstate-s3-creds.sh" ]; then
  source "$HOME/.oci/oci-tfstate-s3-creds.sh"
  export AWS_ACCESS_KEY_ID="$OCI_TFSTATE_ACCESS_KEY" AWS_SECRET_ACCESS_KEY="$OCI_TFSTATE_SECRET_KEY"
fi
timeout 40s tofu output -json | jq '{public_ips: .control_plane_public_ips.value, private_ips: .control_plane_private_ips.value, bastion_id: .bastion_id.value}'
timeout 40s tofu state show -no-color module.cluster.oci_core_instance.control_plane | grep -E '^    (id|public_ip|private_ip|state|display_name) +='

curl --silent --show-error --connect-timeout 5 --max-time 10 ifconfig.me; oci bastion session create-managed-ssh --help | grep -A 10 -E -- '--max-wait-seconds|--wait-for-state|--wait-interval-seconds'; command -v shellcheck; getent ahostsv4 ifconfig.me