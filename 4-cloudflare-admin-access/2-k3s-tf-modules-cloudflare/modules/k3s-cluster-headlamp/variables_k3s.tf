// Copyright (c) 2017, 2024, Oracle and/or its affiliates. All rights reserved.
// Licensed under the Mozilla Public License v2.0


variable "ssh_user" {
  type = string
  #default = "opc" #oracle linux 
  default = "ubuntu"
}

variable "ansible_inventory_path" {
  description = "Where to render the Ansible inventory file. Defaults to this module's own directory (useful when applied standalone); the k3s-cluster-headlamp deployment overrides this to the shared PUBLIC_RELEASE/ansible/inventory.ini."
  type        = string
  default     = null
}

variable "operating_system" {
  type    = string
  default = "Canonical Ubuntu"
}

variable "operating_system_version" {
  type    = string
  default = "24.04"
}

# tenancy_ocid is used directly by this module's data sources (image lookup,
# availability domain). user_ocid/fingerprint/private_key_path/region are
# provider-only concerns and belong to the calling root module's
# `provider "oci"` block, not here.
variable "tenancy_ocid" {}
variable "compartment_ocid" {
  description = "Target compartment for lab resources. Leave unset to use the root compartment (the tenancy OCID)."
  type        = string
  default     = null
}

variable "network_compartment_ocid" {
  description = "Compartment that contains the shared network resources discovered by tags. Leave unset to reuse compartment_ocid, then tenancy_ocid."
  type        = string
  default     = null
}

variable "vcn_id" {
  description = "Explicit VCN OCID, e.g. module.network.vcn_id when composed in the same root as the network module. Leave null to auto-discover by network_project/network_env tags (standalone use against a separately-managed network)."
  type        = string
  default     = null
}

variable "subnet_id" {
  description = "Explicit subnet OCID, e.g. module.network.public_subnet_ids[0] when composed in the same root as the network module. Leave null to auto-discover by network_project/network_env tags (standalone use against a separately-managed network)."
  type        = string
  default     = null
}


# Repo name is same as projectcheck "name" {
# using milestone for project name
variable "repo" {
  description = "Repository name"
  type        = string
  default     = "oci-cka-shared-gitops-vllm-internal"
}

# must match what is used in shared network 
variable "network_project" {
  description = "Network Project name"
  type        = string
  default     = "k3s-ha-pg-cloudflare"
}

# currently set to milestone
variable "project" {
  description = "Project name"
  type        = string
  default     = "k3s-ha-pg-cloudflare"
}

#IMPORTANT Must match shared network tags
variable "network_env" {
  description = "Project name"
  type        = string
  default     = "platform"
}

# Tag metadata
variable "env" {
  description = "Environment tag (dev, test, prod, k8s, etc.)"
  type        = string
  default     = "platform"
}
variable "ssh_public_key_path" {
  description = "Path to the SSH public key file to inject into the OCI instances, for example ~/.ssh/id_ed25519.pub"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH public key file to inject into the OCI instances, for example ~/.ssh/id_ed25519.pub"
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "my_ip" {
  description = "Public IP CIDR allowed to reach SSH on the lab nodes, for example 203.0.113.10/32."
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

variable "instance_image_ocid" {
  description = "Ubuntu 24.04 image OCID override. Leave null to discover the latest matching image for each shape."
  type        = string
  default     = null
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
  description = "Path to user_data template"
  type        = string
  default     = "user_data_ubuntu-k3s.tpl"
}

variable "availability_domain_number" {
  description = "Availability domain number to target for instance and subnet placement. Change this if OCI reports host capacity issues in the default AD."
  type        = number
  default     = 1
}