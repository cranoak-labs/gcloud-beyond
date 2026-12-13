# Single root composing the whole demo stack: shared network, then the k3s
# control-plane cluster. One state (backend.tf), one `tofu apply`.
#
# Why one root instead of two separate states: once network and cluster are
# always built/destroyed together as one demo stack, composing them in a
# single root is the standard Terraform/OpenTofu pattern — it gives a
# correct, explicit dependency graph (module.cluster depends on
# module.network's real outputs, not a live tag-based rediscovery of
# resources that may not exist yet) and removes the need for workarounds
# like a symlinked shared-tfvars file across multiple root configs.
#
# modules/k3s-cluster-headlamp can still be used standalone against a
# separately-managed network (it falls back to tag-based discovery when
# vcn_id/subnet_id aren't passed in) — that path just isn't used here.

terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

module "network" {
  source = "./modules/oci-shared-network"

  tenancy_ocid     = var.tenancy_ocid
  compartment_ocid = var.compartment_ocid

  vcn_cidr             = var.vcn_cidr
  public_subnet_count  = var.public_subnet_count
  private_subnet_count = var.private_subnet_count
  all_public_subnets   = var.all_public_subnets
  all_private_subnets  = var.all_private_subnets
  my_ip                = var.my_ip

  env     = var.env
  repo    = var.repo
  project = var.project

  availability_domain_number = var.availability_domain_number
}

module "cluster" {
  source = "./modules/k3s-cluster-headlamp"

  # Direct references to the network module's real outputs — the
  # dependency graph this creates is what makes a from-scratch `tofu apply`
  # build network-then-cluster correctly and automatically, with no tag
  # matching or timing assumptions involved.
  vcn_id    = module.network.vcn_id
  subnet_id = module.network.public_subnet_ids[0]

  tenancy_ocid     = var.tenancy_ocid
  compartment_ocid = var.compartment_ocid

  ssh_user             = var.ssh_user
  ssh_public_key_path  = var.ssh_public_key_path
  ssh_private_key_path = var.ssh_private_key_path
  my_ip                = var.my_ip

  # Ansible/inventory lives at PUBLIC_RELEASE/ansible, a sibling of this root.
  ansible_inventory_path = "${path.root}/ansible/inventory.ini"

  operating_system         = var.operating_system
  operating_system_version = var.operating_system_version
  instance_image_ocid      = var.instance_image_ocid

  env     = var.env
  repo    = var.repo
  project = var.project

  control_plane_name       = var.control_plane_name
  control_plane_hostname   = var.control_plane_hostname
  control_plane_shape      = var.control_plane_shape
  control_plane_ocpus      = var.control_plane_ocpus
  control_plane_memory_gbs = var.control_plane_memory_gbs

  cluster_name        = var.cluster_name
  cluster_environment = var.cluster_environment

  private_cidr     = var.private_cidr
  k3s_cluster_cidr = var.k3s_cluster_cidr
  k3s_service_cidr = var.k3s_service_cidr
  k3s_version      = var.k3s_version
  user_data_file   = var.user_data_file

  availability_domain_number = var.availability_domain_number
}

module "cloudflare_tunnel" {
  source = "./modules/cloudflare-tunnel"

  cluster_name           = var.cluster_name
  control_plane_hostname = module.cluster.control_plane_hostnames[0]
  ansible_host_vars_path = "${path.root}/ansible/host_vars/${module.cluster.control_plane_hostnames[0]}/cloudflare-api-tunnel.yml"

  cloudflare_account_id            = var.cloudflare_account_id
  cloudflare_zone_id               = var.cloudflare_zone_id
  cloudflare_tunnel_hostname       = var.cloudflare_tunnel_hostname
  cloudflare_access_allowed_emails = var.cloudflare_access_allowed_emails
}

# Second, independent tunnel publishing the Headlamp web UI (see
# modules/cloudflare-headlamp-tunnel/cloudflare.tf). Its cloudflared
# connector runs *inside the cluster* (ansible/cloudflare-headlamp-tunnel.yml),
# not on the host, so it only needs the control-plane hostname for the
# host_vars path - it does not touch the node's own systemd/network setup.
module "cloudflare_headlamp_tunnel" {
  source = "./modules/cloudflare-headlamp-tunnel"

  cluster_name           = var.cluster_name
  ansible_host_vars_path = "${path.root}/ansible/host_vars/${module.cluster.control_plane_hostnames[0]}/cloudflare-headlamp-tunnel.yml"

  cloudflare_account_id            = var.cloudflare_account_id
  cloudflare_zone_id               = var.cloudflare_zone_id
  cloudflare_team_name             = var.cloudflare_team_name
  cloudflare_tunnel_hostname       = var.cloudflare_headlamp_tunnel_hostname
  cloudflare_access_allowed_emails = var.cloudflare_headlamp_access_allowed_emails
}
