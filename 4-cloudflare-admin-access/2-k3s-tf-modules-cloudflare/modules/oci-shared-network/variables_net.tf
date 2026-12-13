variable "tenancy_ocid" {
  description = "OCI tenancy OCID used for authentication and as the default root compartment."
  type        = string
}

# Network CIDRs
variable "vcn_cidr" {
  description = "CIDR used for VCN"
  type        = string
  default     = "10.1.0.0/16"
}


# variable "public_subnet_cidr" {
#   description = "CIDR for public subnet"
#   type        = string
#   default     = "10.1.20.0/24"
# }

# variable "private_subnet_cidr" {
#   description = "CIDR for private subnet"
#   type        = string
#   default     = "10.1.21.0/24"
# }

variable "public_subnet_count" {
  description = "Number of public subnets to create. Always Free should normally keep this at 1."
  type        = number
  default     = 1
}

variable "private_subnet_count" {
  description = "Number of private subnets to create. Always Free should normally keep this at 0."
  type        = number
  default     = 0
}

variable "all_public_subnets" {
  description = "Ordered list of public subnet CIDRs. The first public_subnet_count CIDRs are created."
  type        = list(string)
  default     = ["10.1.20.0/24", "10.1.22.0/24", "10.1.24.0/24"]
}

variable "all_private_subnets" {
  description = "Ordered list of private subnet CIDRs. The first private_subnet_count CIDRs are created."
  type        = list(string)
  default     = ["10.1.21.0/24", "10.1.23.0/24", "10.1.25.0/24"]
}

variable "my_ip" {
  description = "Optional caller IP CIDR kept for compatibility with shared tfvars files."
  type        = string
  default     = null
}


# user_ocid/fingerprint/private_key_path/region are provider-only concerns
# and belong to the calling root module's `provider "oci"` block, not here.

variable "compartment_ocid" {
  description = "Target compartment for lab resources. Leave unset to use the root compartment."
  type        = string
  default     = null
}

# Tag metadata
variable "env" {
  description = "Environment tag (dev, test, prod, k8s, etc.)"
  type        = string
  default     = "platform"
}

# Repo name is same as projectcheck "name" {
# using milestone for project name
variable "repo" {
  description = "Repository name"
  type        = string
  default     = "oci-cka-shared-gitops-vllm-internal"
}

# currently set to milestone
variable "project" {
  description = "Project name"
  type        = string
  default     = "k3s-ha-pg-cloudflare"
}


# Availability domain
variable "availability_domain_number" {
  description = "Availability domain number"
  type        = number
  default     = 1
}
