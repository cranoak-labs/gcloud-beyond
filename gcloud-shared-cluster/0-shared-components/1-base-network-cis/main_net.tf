terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 8.0"
    }
  }
  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/base-network"
  }
}

provider "google" {
  project = local.project_id
  region  = var.region
}

locals {
  # Common resource tags/labels shared across all tofu stacks in this lab.
  common_labels = {
    repo = "gcloud-beyond"
    iac  = "tofu"
    env  = "demo"
  }

  #state_bucket_name = replace(local.common_labels.domain, ".", "-")
  state_bucket_name = "cranoak-org-tofu-state"
  project_name      = "cranoak-share-platform"
  project_id        = local.project_name
  vpc_name          = "${local.project_name}-vpc"
}

module "base_network" {
  source = "./network"

  region      = var.region
  vpc_name    = local.vpc_name
  subnet_cidr = var.subnet_cidr
}

# module "compute" {
#   source = "./1-2-compute"
#   #count  = var.enable_compute ? 1 : 0
#   count = var.instance_count

#   machine_type    = var.machine_type
#   vpc_id          = module.base_network.vpc_id
#   subnet_id       = module.base_network.subnet_id
#   zone            = coalesce(var.zone, "${var.region}-b")
#   ssh_user        = var.ssh_user
#   public_key_path = var.public_key_path
#   my_ip           = var.my_ip
# }