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
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }

  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/cloudflare-admin-access"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

# Looking up the zone by name (instead of hardcoding zone_id/account_id)
# means cranoak.org's Cloudflare zone_id and account_id never need to be
# pasted into tfvars or env vars - just the domain name, which isn't secret.
data "cloudflare_zone" "domain" {
  filter = {
    name = var.cloudflare_domain
  }
}

locals {
  cloudflare_zone_id    = data.cloudflare_zone.domain.id
  cloudflare_account_id = data.cloudflare_zone.domain.account.id
}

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
