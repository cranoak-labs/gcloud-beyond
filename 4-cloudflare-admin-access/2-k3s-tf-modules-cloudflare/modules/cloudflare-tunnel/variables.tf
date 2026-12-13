variable "cluster_name" {
  description = "Cluster tag value used to name the Cloudflare Tunnel and Access application."
  type        = string
}

variable "control_plane_hostname" {
  description = "Hostname of the k3s control-plane node (e.g. module.cluster.control_plane_hostnames[0]). Only used to name the generated host_vars file."
  type        = string
}

variable "ansible_host_vars_path" {
  description = "Where to render the host_vars file carrying cloudflare_tunnel_token, e.g. PUBLIC_RELEASE_ROOT/ansible/host_vars/HOSTNAME.yml."
  type        = string
}

variable "cloudflare_account_id" {
  description = "Cloudflare account ID, shown in the sidebar of any zone overview page in the Cloudflare dashboard."
  type        = string
}

variable "cloudflare_zone_id" {
  description = "Cloudflare zone ID for the domain that will host the tunnel hostname, shown in the sidebar of the zone overview page."
  type        = string
}

variable "cloudflare_tunnel_hostname" {
  description = "Public hostname that proxies to the k3s API server through Cloudflare Tunnel."
  type        = string
}

variable "cloudflare_access_allowed_emails" {
  description = "Email addresses allowed through the Cloudflare Access policy guarding cloudflare_tunnel_hostname."
  type        = list(string)
}
