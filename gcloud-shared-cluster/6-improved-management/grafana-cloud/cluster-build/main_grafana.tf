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
    grafana = {
      source  = "grafana/grafana"
      version = ">= 5.0, < 6.0"
    }
  }

  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/grafana-cloud"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# Bootstrap credential - a Grafana Cloud Access Policy Token with just
# accesspolicies:read/write/delete scope, created by hand in the Grafana
# Cloud UI (Administration > Users and access > Access Policies) because
# nothing in Grafana Cloud can be created by Terraform until something
# already has permission to call its API. Same bootstrap problem
# 3-cloudflare-admin-access solves by creating the Cloudflare API token in
# the dashboard instead of with a cloudflare_api_token resource - never
# replace this with a grafana_cloud_access_policy_token resource, since
# that would need the very credential it's trying to create.
provider "grafana" {
  cloud_access_policy_token = var.grafana_cloud_access_policy_token
}

# This stage owns no cluster infrastructure of its own - it just resolves
# the live control-plane VM from the k3s-test-cluster state (same pattern
# as 4-vllm/main_vllm.tf) and regenerates inventory.ini from it, so
# Ansible always targets the current VM/IP without hardcoding anything
# here.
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
