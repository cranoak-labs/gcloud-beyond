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
    prefix = "0-shared-platform-project/k3s-test-cluster"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

data "terraform_remote_state" "base_network" {
  backend = "gcs"
  config = {
    bucket = var.state_bucket
    prefix = "0-shared-platform-project/base-network"
  }
}

data "google_compute_subnetwork" "base" {
  project = var.project_id
  region  = var.region
  name    = data.terraform_remote_state.base_network.outputs.subnet_name
}

module "compute" {
  source = "./compute"
  count  = var.instance_count

  project_id      = var.project_id
  image_name      = var.image_name
  machine_type    = var.machine_type
  vpc_id          = data.terraform_remote_state.base_network.outputs.vpc_id
  subnet_id       = data.terraform_remote_state.base_network.outputs.subnet_id
  zone            = coalesce(var.zone, "${var.region}-b")
  ssh_user        = var.ssh_user
  public_key_path = var.public_key_path
  my_ip           = var.my_ip
}

resource "local_file" "ansible_inventory" {
  count = var.instance_count

  filename = "${path.module}/inventory.ini"
  content = templatefile("${path.module}/inventory.tpl", {
    control_plane_name         = one(module.compute[*].instance_name)
    control_plane_public_ip    = one(module.compute[*].public_ip)
    control_plane_private_ip   = one(module.compute[*].private_ip)
    control_plane_private_cidr = data.google_compute_subnetwork.base.ip_cidr_range
    ssh_user                   = var.ssh_user
    ssh_private_key_path       = pathexpand(var.private_key_path)
  })
  file_permission = "0600"
}