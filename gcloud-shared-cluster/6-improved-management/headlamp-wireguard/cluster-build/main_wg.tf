terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 8.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.5.0"
    }
  }

  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/headlamp-wireguard"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# This stage owns no cluster infrastructure of its own - it just resolves
# the live control-plane VM and VPC from the k3s-test-cluster state (same
# pattern as 4-vllm/main_vllm.tf) and regenerates inventory.ini from it,
# so Ansible always targets the current VM/IP without hardcoding anything
# here. The one piece of real infrastructure this stage does own is the
# firewall rule below, opening the WireGuard UDP port on that same VPC.
data "terraform_remote_state" "k3s_cluster" {
  backend = "gcs"
  config = {
    bucket = var.state_bucket
    prefix = "0-shared-platform-project/k3s-test-cluster"
  }
}

locals {
  cluster = data.terraform_remote_state.k3s_cluster.outputs
}

data "google_compute_instance" "control_plane" {
  project = local.cluster.project_id
  zone    = local.cluster.zone
  name    = local.cluster.instance_name
}

data "google_compute_subnetwork" "base" {
  project = local.cluster.project_id
  region  = var.region
  name    = local.cluster.subnet_name
}

resource "local_file" "ansible_inventory" {
  filename = "${path.module}/inventory.ini"
  content = templatefile("${path.module}/inventory.tpl", {
    control_plane_name         = data.google_compute_instance.control_plane.name
    control_plane_public_ip    = data.google_compute_instance.control_plane.network_interface[0].access_config[0].nat_ip
    control_plane_private_ip   = data.google_compute_instance.control_plane.network_interface[0].network_ip
    control_plane_private_cidr = data.google_compute_subnetwork.base.ip_cidr_range
    ssh_user                   = var.ssh_user
    ssh_private_key_path       = pathexpand(var.private_key_path)
  })
  file_permission = "0600"

  lifecycle {
    precondition {
      condition     = data.google_compute_instance.control_plane.current_status == "RUNNING"
      error_message = "The control-plane VM must be RUNNING to have a public IP. Resume or start it, then re-run tofu apply."
    }
  }
}

# Opens the WireGuard UDP port to the control-plane VM. Firewalld is
# disabled on this VM (2-cis-k3s-test-cluster's node_prep role -
# "handled via k3s-host-firewall and cloud security rules"), so this GCP
# firewall rule is the only thing standing between "server up" and "client
# handshake actually reaches it." Uses the "k3s" network tag, which every
# control-plane VM gets unconditionally (unlike "ssh", which only gets
# attached when var.my_ip was set at VM-creation time - see
# 2-cis-k3s-test-cluster/compute/compute.tf), so this rule doesn't depend
# on how that stage happened to be applied.
resource "google_compute_firewall" "allow_wireguard" {
  name    = "allow-wireguard"
  network = local.cluster.vpc_id

  allow {
    protocol = "udp"
    ports    = [tostring(var.wireguard_listen_port)]
  }

  source_ranges = var.wireguard_source_ranges

  target_tags = ["k3s"]
}
