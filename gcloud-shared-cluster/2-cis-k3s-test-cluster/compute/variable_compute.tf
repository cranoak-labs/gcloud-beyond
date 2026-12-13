variable "project_id" {
  description = "Google Cloud project ID containing the image and VM."
  type        = string
}

variable "image_name" {
  description = "Exact Packer-built image name."
  type        = string
}

variable "machine_type" {
  description = "Opt in to the public lab VM and its firewall rules. A public IPv4 address and traffic may incur charges."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the VM firewall rules."
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID for the VM network interface."
  type        = string
}

variable "zone" {
  description = "Google Cloud zone for the web VM."
  type        = string
}

variable "ssh_user" {
  description = "Linux username associated with the SSH public key."
  type        = string
}

variable "public_key_path" {
  description = "Optional path to the SSH public key file."
  type        = string
  default     = null
}

variable "my_ip" {
  description = "Optional public IPv4 /32 CIDR allowed to connect to SSH."
  type        = string
  default     = null

  validation {
    condition     = var.my_ip == null ? true : can(cidrnetmask(var.my_ip)) && endswith(var.my_ip, "/32")
    error_message = "SSH requires a single IPv4 address in /32 CIDR notation."
  }
}
