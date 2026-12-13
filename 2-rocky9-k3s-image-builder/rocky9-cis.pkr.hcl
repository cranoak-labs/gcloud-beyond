packer {
  required_plugins {
    googlecompute = {
      version = ">= 1.1.4"
      source  = "github.com/hashicorp/googlecompute"
    }
    ansible = {
      version = ">= 1.1.1"
      source  = "github.com/hashicorp/ansible"
    }
  }
}

variable "project_id" {
  type = string
}

variable "zone" {
  type    = string
  default = "us-east1-b"
}

# Uses default if not specified and default is there
variable "network" {
  type    = string
  default = ""
}

variable "k3s_channel" {
  type        = string
  description = "K3s release channel to install in the image."
  default     = "stable"
}

source "googlecompute" "rocky9" {
  project_id              = var.project_id
  source_image_family     = "rocky-linux-9"
  source_image_project_id = ["rocky-linux-cloud"]

  zone              = var.zone
  machine_type      = "e2-standard-2"
  disk_size         = 20
  disk_type         = "pd-balanced"

  ssh_username      = "packer"
  image_name        = "rocky9-k3s-base-{{timestamp}}"
  image_family      = "rocky9-k3s-base"
  image_description = "Rocky Linux 9 CIS-hardened and prepared with K3s binaries"
  
  # use default if not set.  default allows inbound ssh
  # network    = "cranoak-share-platform-vpc-public"
  # subnetwork = "cranoak-share-platform-public"

  tags              = ["packer-build", "ssh"]
}

build {
  name    = "rocky9-k3s-base"
  sources = ["source.googlecompute.rocky9"]

  provisioner "shell-local" {
    command = "ANSIBLE_CONFIG=./ansible/ansible.cfg ansible-galaxy collection install --no-cache --force -r ./ansible/collections/requirements.yml --collections-path ./ansible/collections"
  }

  provisioner "ansible" {
    playbook_file = "./ansible/image.yml"
    galaxy_file   = "./ansible/requirements.yml"
    user          = "packer"
    extra_arguments = [
      "--extra-vars",
      "ansible_python_interpreter=/usr/bin/python3 k3s_channel=${var.k3s_channel}"
    ]
    ansible_env_vars = [
      "ANSIBLE_CONFIG=./ansible/ansible.cfg",
      "ANSIBLE_HOST_KEY_CHECKING=False"
    ]
  }
}