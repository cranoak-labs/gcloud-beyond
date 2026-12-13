mock_provider "google" {
  mock_data "google_compute_image" {
    defaults = {
      self_link = "projects/example-project/global/images/rocky9"
    }
  }
}

run "iap_rule_targets_scan_vm_without_direct_ssh" {
  command = plan

  module {
    source = "./compute"
  }

  variables {
    project_id   = "example-project"
    machine_type = "e2-standard-2"
    zone         = "us-east1-b"
    vpc_id       = "projects/example-project/global/networks/example-vpc"
    subnet_id    = "projects/example-project/regions/us-east1/subnetworks/example-subnet"
    ssh_user     = "rocky"
  }

  assert {
    condition = (
      google_compute_firewall.allow_iap_ssh.network == var.vpc_id &&
      google_compute_firewall.allow_iap_ssh.source_ranges == toset(["35.235.240.0/20"]) &&
      one(google_compute_firewall.allow_iap_ssh.allow).protocol == "tcp" &&
      toset(one(google_compute_firewall.allow_iap_ssh.allow).ports) == toset(["22"]) &&
      contains(google_compute_instance.k3s_vm.tags, one(google_compute_firewall.allow_iap_ssh.target_tags)) &&
      length(google_compute_firewall.allow_ssh_and_k8s_api) == 0
    )
    error_message = "IAP SSH must reach the scan VM without enabling the direct SSH rule."
  }
}
