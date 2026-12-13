mock_provider "google" {
  mock_data "google_compute_image" {
    defaults = {
      self_link = "https://www.googleapis.com/compute/v1/projects/cranoak-share-platform/global/images/rocky9-k3s-base-1796424702"
    }
  }
  mock_data "google_compute_subnetwork" {
    defaults = {
      ip_cidr_range = "10.10.0.0/24"
    }
  }
}

mock_provider "local" {}

override_data {
  target = data.terraform_remote_state.base_network
  values = {
    outputs = {
      vpc_name    = "cranoak-share-platform-vpc"
      vpc_id      = "projects/cranoak-share-platform/global/networks/cranoak-share-platform-vpc"
      subnet_name = "cranoak-share-platform-vpc-public"
      subnet_id   = "projects/cranoak-share-platform/regions/us-east1/subnetworks/cranoak-share-platform-vpc-public"
    }
  }
}

run "uses_shared_project_network_and_pinned_image" {
  command = plan

  assert {
    condition     = output.project_id == "cranoak-share-platform" && output.subnet_name == "cranoak-share-platform-vpc-public"
    error_message = "The cluster must use the shared project and network."
  }

  assert {
    condition     = module.compute[0].image == "https://www.googleapis.com/compute/v1/projects/cranoak-share-platform/global/images/rocky9-k3s-base-1796424702"
    error_message = "The VM must use the selected Packer-built image."
  }
}

run "can_disable_cluster_vm" {
  command = plan

  variables {
    instance_count = 0
  }

  assert {
    condition     = output.instance_name == null && output.public_ip == null
    error_message = "Disabling the VM must not create cluster connection outputs."
  }
}

run "reject_multiple_cluster_vms" {
  command = plan

  variables {
    instance_count = 2
  }

  expect_failures = [var.instance_count]
}
