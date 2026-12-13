# 0-project variables
variable "org_id" {
  description = "Google Cloud organization ID to create the project under. Set exactly one of org_id or folder_id."
  type        = string
  default     = null
}

# variable "domain-name" {
#   description = "Project domain name"
#   type        = string
#   default     = "cranoak.org"
# }

variable "folder_id" {
  description = "Google Cloud folder ID to create the project under. Set exactly one of org_id or folder_id."
  type        = string
  default     = null
}

variable "billing_account" {
  description = "Billing account ID to link to the new project, exported by setenv-tofu-project.sh."
  type        = string
  nullable    = false
}

variable "project_name" {
  description = "Prefix for the generated project ID and display name. A random suffix keeps the project ID globally unique."
  type        = string
  default     = ""
}
# variable "project_name_prefix" {
#   description = "Prefix for the generated project ID and display name. A random suffix keeps the project ID globally unique."
#   type        = string
#   default     = "ckad-trial300"
# }

# variable "project_domain" {
#   description = "Prefix for the generated project ID and display name. A random suffix keeps the project ID globally unique."
#   type        = string
#   default     = "cranoaklabs-org"
# }

variable "enabled_services" {
  description = "APIs to enable on the new project."
  type        = list(string)
  default = [
    "compute.googleapis.com",
    "storage.googleapis.com",
  ]
}

variable "create_state_bucket" {
  description = "Create the GCS bucket used as remote state for the other tofu stacks (e.g. 1-base-network-and-compute)."
  type        = bool
  default     = true
  nullable    = false
}

variable "state_bucket_location" {
  description = "Location for the remote state bucket."
  type        = string
  default     = "us-east1"
}
