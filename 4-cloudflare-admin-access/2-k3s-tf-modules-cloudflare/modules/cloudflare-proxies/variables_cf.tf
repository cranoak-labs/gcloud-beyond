// Copyright (c) 2017, 2024, Oracle and/or its affiliates. All rights reserved.
// Licensed under the Mozilla Public License v2.0

###############################################
# Control-plane access (discovered from the
# k3s-cluster-headlamp state, see data_cf.tf)
###############################################

variable "cluster_name" {
  description = "Cluster tag value used to name the Cloudflare Tunnel and Access application. Should match the k3s-cluster-headlamp cluster_name."
  type        = string
  default     = "oci-k3s"
}

variable "ssh_user" {
  description = "SSH user on the k3s control-plane node, used by the rendered Ansible inventory."
  type        = string
  default     = "ubuntu"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH private key used by Ansible to reach the control-plane node."
  type        = string
  default     = "~/.ssh/id_ed25519"
}

###############################################
# Credentials to read the k3s-cluster-headlamp
# state out of OCI Object Storage (see data_cf.tf
# and setenv.sh). Distinct from this state's own
# R2 backend credentials (ambient AWS_* vars).
###############################################

variable "oci_s3_access_key" {
  description = "OCI Customer Secret Key access key, used only to read the k3s-cluster-headlamp remote state."
  type        = string
  sensitive   = true
}

variable "oci_s3_secret_key" {
  description = "OCI Customer Secret Key secret key, used only to read the k3s-cluster-headlamp remote state."
  type        = string
  sensitive   = true
}

###############################################
# Cloudflare Tunnel (remotely-managed, see cloudflare.tf)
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
