variable "project_id" {
  description = "Google Cloud project containing the shared network, image, and cluster VM."
  type        = string
  default     = "cranoak-share-platform"
  nullable    = false
}

variable "state_bucket" {
  description = "GCS bucket containing the shared-network OpenTofu state."
  type        = string
  default     = "cranoak-org-tofu-state"
}

variable "image_name" {
  description = "Exact Packer-built image name; update explicitly after validating a new image."
  type        = string
  default     = "rocky9-k3s-base-1796424702"
  nullable    = false
}

variable "region" {
  description = "Google Cloud region for the cluster VM."
  type        = string
  default     = "us-east1"
  nullable    = false

  validation {
    condition     = var.instance_count == 0 || contains(["us-west1", "us-central1", "us-east1"], var.region)
    error_message = "When instance_count is 1, region must be us-west1, us-central1, or us-east1."
  }
}

variable "instance_count" {
  description = "Number of single-node K3s control planes to create (0 or 1)."
  type        = number
  default     = 1

  validation {
    condition     = var.instance_count == 0 || var.instance_count == 1
    error_message = "This stack supports only zero or one K3s control-plane instance."
  }
}

variable "machine_type" {
  description = "Compute Engine machine type for the K3s control plane and monitoring workloads."
  type        = string
  default     = "n2-standard-4"

  validation {
    condition     = contains(["e2-standard-2", "e2-standard-4", "e2-highmem-2", "e2-highmem-4", "n2-standard-2", "n2-standard-4", "n1-standard-2"], var.machine_type)
    error_message = "Choose a supported machine type: e2-standard-2, e2-standard-4, e2-highmem-2, e2-highmem-4, n2-standard-2, n2-standard-4, or n1-standard-2."
  }
}

variable "zone" {
  description = "Optional VM zone. Defaults to zone b in the selected region."
  type        = string
  default     = null

  validation {
    condition     = var.zone == null ? true : can(regex("^${var.region}-[a-z]$", var.zone))
    error_message = "The VM zone must be in the selected region."
  }
}

variable "ssh_user" {
  description = "Linux username associated with the SSH public key."
  type        = string
  default     = "rocky"

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.ssh_user))
    error_message = "The SSH user must be a lowercase Linux username containing only letters, digits, underscores, and hyphens."
  }
}

variable "public_key_path" {
  description = "SSH public key path. Set with my_ip to enable SSH."
  type        = string
  default     = null
}

variable "private_key_path" {
  description = "Private SSH key path used by Ansible to connect to the VM."
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "my_ip" {
  description = "Operator public IPv4 address as a /32 CIDR for SSH and Kubernetes API access."
  type        = string
  default     = null

  validation {
    condition     = var.my_ip == null ? true : can(cidrnetmask(var.my_ip)) && endswith(var.my_ip, "/32")
    error_message = "SSH access requires a single public IPv4 address in /32 CIDR notation."
  }
}
