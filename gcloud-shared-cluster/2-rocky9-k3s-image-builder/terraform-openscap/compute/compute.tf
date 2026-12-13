locals {
  # Common resource tags/labels shared across all tofu stacks in this lab.
  common_labels = {
    repo = "gcloud-beyond"
    iac  = "tofu"
    env  = "demo"
  }
}

# Dynamically resolve the latest Rocky Linux 9 K3s image built by Packer
data "google_compute_image" "rocky9_k3s_base" {
  family  = "rocky9-k3s-base"
  project = var.project_id
}

resource "google_compute_instance" "k3s_vm" {
  name         = "openscap-scan"
  machine_type = var.machine_type
  zone         = var.zone

  tags   = var.my_ip == null ? ["openscap-scan"] : ["openscap-scan", "openscap-scan-ssh"]
  labels = local.common_labels

  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = data.google_compute_image.rocky9_k3s_base.self_link
      type  = "pd-balanced"
      size  = 50 # Must be >= Packer disk_size (20 GB); 50 GB for Rancher + LLM images/models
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
    ssh_user             = var.ssh_user
    openscap_scan_script = file("${path.module}/../openscap/first-boot-scan.sh")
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

  name    = "allow-openscap-scan-ssh"
  network = var.vpc_id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = [
    var.my_ip
  ]

  target_tags = [
    "openscap-scan-ssh"
  ]
}

resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "allow-openscap-scan-iap-ssh"
  network = var.vpc_id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["openscap-scan"]
}
