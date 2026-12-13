# Provider authentication (set via setenv.sh / TF_VAR_*)
variable "tenancy_ocid" {
  description = "OCI tenancy OCID used for authentication and as the default root compartment."
  type        = string
}

variable "user_ocid" {
  type = string
}

variable "fingerprint" {
  type = string
}

variable "private_key_path" {
  type = string
}

variable "region" {
  type    = string
  default = "us-ashburn-1"
}

variable "compartment_ocid" {
  description = "Target compartment for lab resources. Leave unset to use the root compartment."
  type        = string
  default     = null
}

variable "my_ip" {
  description = "Public IP CIDR allowed to reach SSH / create Bastion sessions, for example 203.0.113.10/32."
  type        = string
}

###############################################
# Cloudflare Tunnel (module "cloudflare_tunnel")
###############################################

variable "cloudflare_api_token" {
  description = "Cloudflare API token with permissions: Account > Cloudflare Tunnel > Edit, Account > Cloudflare One Connector: cloudflared > Edit, Account > Access: Apps and Policies > Edit, Zone > DNS > Edit (scoped to cloudflare_zone_id)."
  type        = string
  sensitive   = true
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
  default     = "k3s.cranoaklabs.org"
}

variable "cloudflare_access_allowed_emails" {
  description = "Email addresses allowed through the Cloudflare Access policy guarding cloudflare_tunnel_hostname."
  type        = list(string)
}

###############################################
# Cloudflare Headlamp Tunnel (module "cloudflare_headlamp_tunnel")
###############################################

variable "cloudflare_team_name" {
  description = "Zero Trust team name (the <team-name> in <team-name>.cloudflareaccess.com), used for origin-side Access JWT validation on the Headlamp tunnel. Shown in Zero Trust > Settings > Custom Pages, or in the URL of your team's Access login page."
  type        = string
}

variable "cloudflare_headlamp_tunnel_hostname" {
  description = "Public hostname that proxies to the Headlamp UI through Cloudflare Tunnel."
  type        = string
  default     = "k8admin.cranoaklabs.org"
}

variable "cloudflare_headlamp_access_allowed_emails" {
  description = "Email addresses allowed through the Cloudflare Access policy guarding cloudflare_headlamp_tunnel_hostname. Headlamp's service account has cluster-admin - keep this list to approved administrators only; it need not match cloudflare_access_allowed_emails."
  type        = list(string)
}

###############################################
# Tag metadata (shared by network + cluster)
###############################################

variable "env" {
  description = "Environment tag (dev, test, prod, k8s, etc.)"
  type        = string
  default     = "platform"
}

variable "repo" {
  description = "Repository name"
  type        = string
  default     = "oci-cka-shared-gitops-vllm-internal"
}

variable "project" {
  description = "Project name"
  type        = string
  default     = "k3s-ha-pg-cloudflare"
}

variable "availability_domain_number" {
  description = "Availability domain number to target for network and instance placement."
  type        = number
  default     = 1
}

###############################################
# Network (module "network")
###############################################

variable "vcn_cidr" {
  description = "CIDR used for VCN"
  type        = string
  default     = "10.1.0.0/16"
}

variable "public_subnet_count" {
  description = "Number of public subnets to create. Always Free should normally keep this at 1."
  type        = number
  default     = 1
}

variable "private_subnet_count" {
  description = "Number of private subnets to create. Always Free should normally keep this at 0."
  type        = number
  default     = 0
}

variable "all_public_subnets" {
  description = "Ordered list of public subnet CIDRs. The first public_subnet_count CIDRs are created."
  type        = list(string)
  default     = ["10.1.20.0/24", "10.1.22.0/24", "10.1.24.0/24"]
}

variable "all_private_subnets" {
  description = "Ordered list of private subnet CIDRs. The first private_subnet_count CIDRs are created."
  type        = list(string)
  default     = ["10.1.21.0/24", "10.1.23.0/24", "10.1.25.0/24"]
}

###############################################
# Cluster (module "cluster")
###############################################

variable "ssh_user" {
  type    = string
  default = "ubuntu"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key file to inject into the OCI instances, for example ~/.ssh/id_ed25519.pub"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH private key file to inject into the OCI instances, for example ~/.ssh/id_ed25519"
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "operating_system" {
  type    = string
  default = "Canonical Ubuntu"
}

variable "operating_system_version" {
  type    = string
  default = "24.04"
}

variable "instance_image_ocid" {
  description = "Ubuntu 24.04 image OCID override. Leave null to discover the latest matching image for each shape."
  type        = string
  default     = null
}

variable "control_plane_name" {
  description = "Display name for the single k3s control-plane instance."
  type        = string
  default     = "controlplane-01"
}

variable "control_plane_hostname" {
  description = "Hostname label set on the single k3s control-plane instance."
  type        = string
  default     = "controlplane-01"
}

variable "control_plane_shape" {
  description = "OCI shape for the single k3s control-plane instance."
  type        = string
  default     = "VM.Standard.A1.Flex"
}

variable "control_plane_ocpus" {
  description = "OCPU count for the single k3s control-plane instance."
  type        = number
  default     = 2
}

variable "control_plane_memory_gbs" {
  description = "Memory in GB for the single k3s control-plane instance."
  type        = number
  default     = 12
}

variable "cluster_name" {
  description = "Cluster tag value applied to instances."
  type        = string
  default     = "oci-k3s"
}

variable "cluster_environment" {
  description = "Environment tag value applied to instances."
  type        = string
  default     = "lab"
}

variable "private_cidr" {
  description = "CIDR used for iptables allow rules"
  type        = string
  default     = "10.1.20.0/24"
}

variable "k3s_cluster_cidr" {
  description = "Pod CIDR used by k3s and Cilium. Also applied to host firewall allow rules."
  type        = string
  default     = "10.42.0.0/16"
}

variable "k3s_service_cidr" {
  description = "Service CIDR used by k3s. Also applied to host firewall allow rules."
  type        = string
  default     = "10.43.0.0/16"
}

variable "k3s_version" {
  description = "k3s version for the install script, for example v1.30.4+k3s1. Pinned (not null) so the install script skips the update.k3s.io 'stable channel' lookup, which can intermittently refuse connections from some networks."
  type        = string
  default     = "v1.36.5+k3s1"
}

variable "user_data_file" {
  description = "Path to user_data template, relative to the module directory."
  type        = string
  default     = "user_data_ubuntu-k3s.tpl"
}
