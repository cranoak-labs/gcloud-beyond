locals {
  # Common resource tags/labels shared across all tofu stacks in this lab.
  common_labels = {
    repo = "gcloud-beyond"
    iac  = "tofu"
    env  = "demo"
  }
}

data "google_compute_image" "rocky9_k3s_base" {
  name    = var.image_name
  project = var.project_id
}

resource "google_compute_instance" "k3s_vm" {
  name         = "k3s-vm"
  machine_type = var.machine_type
  zone         = var.zone

  tags   = var.my_ip == null ? ["k3s"] : ["k3s", "ssh"]
  labels = local.common_labels

  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = data.google_compute_image.rocky9_k3s_base.self_link
      type  = "pd-balanced"
      size  = 50
    }
  }

  network_interface {
    subnetwork = var.subnet_id

    access_config {}
  }

  metadata = merge(
    { block-project-ssh-keys = "TRUE" },
    var.public_key_path == null ? {} : {
      ssh-keys = "${var.ssh_user}:${file(pathexpand(var.public_key_path))}"
    }
  )

  metadata_startup_script = templatefile("${path.module}/user_data.tpl", {
    ssh_user = var.ssh_user
  })

  lifecycle {
    ignore_changes = [metadata_startup_script]

    precondition {
      condition     = (var.my_ip == null) == (var.public_key_path == null)
      error_message = "Set both my_ip and public_key_path to enable SSH, or leave both unset."
    }
  }
}

resource "google_compute_firewall" "allow_ssh_and_k8s_api" {
  count = var.my_ip == null ? 0 : 1

  name    = "allow-ssh-k8s-api"
  network = var.vpc_id

  allow {
    protocol = "tcp"
    ports    = ["22", "6443"]
  }

  source_ranges = [
    var.my_ip
  ]

  target_tags = [
    "ssh"
  ]
}

# Cilium ingress NodePorts (Rancher UI). Operator-IP only until the NLB stage.
resource "google_compute_firewall" "allow_cilium_ingress" {
  count = var.my_ip == null ? 0 : 1

  name    = "allow-cilium-ingress"
  network = var.vpc_id

  allow {
    protocol = "tcp"
    ports    = ["30080", "30443"]
  }

  source_ranges = [
    var.my_ip
  ]

  target_tags = [
    "ssh"
  ]
}
