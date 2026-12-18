variable "project_id" {
  description = "Google Cloud project used by the provider."
  type        = string
  default     = "cranoak-share-platform"
  nullable    = false
}

variable "state_bucket" {
  description = "GCS bucket containing the k3s-test-cluster OpenTofu state."
  type        = string
  default     = "cranoak-org-tofu-state"
}

variable "region" {
  description = "Google Cloud region of the cluster subnet."
  type        = string
  default     = "us-east1"
  nullable    = false
}

variable "ssh_user" {
  description = "Linux username Ansible uses to connect to the VM."
  type        = string
  default     = "rocky"

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.ssh_user))
    error_message = "The SSH user must be a lowercase Linux username containing only letters, digits, underscores, and hyphens."
  }
}

variable "private_key_path" {
  description = "Private SSH key path used by Ansible to connect to the VM."
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "wireguard_listen_port" {
  description = "UDP port the WireGuard server listens on - must match wireguard_listen_port in ansible/group_vars/kube_cluster/vars.yml (role default: 51820)."
  type        = number
  default     = 51820
}

variable "wireguard_source_ranges" {
  description = "CIDR ranges allowed to reach the WireGuard UDP port. Defaults to the whole internet, since WireGuard's own handshake (not the firewall) is the real authentication - every packet to a wrong/missing key is silently dropped by the protocol itself. Narrow this to known client IPs for defense in depth if you want it."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
