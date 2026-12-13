# variable "project_id" {
#   description = "Google Cloud project ID, exported by setenv-tofu.sh."
#   type        = string
#   nullable    = false
# }

variable "project_name" {
  description = "Prefix for the generated project ID and display name. A random suffix keeps the project ID globally unique."
  type        = string
  default     = ""
}

# variable "state_bucket" {
#   description = "Optional GCS state bucket override. Defaults to <project_id>-tofu-state."
#   type        = string
#   default     = ""
# }

variable "region" {
  description = "Google Cloud region for the subnet and optional VM."
  type        = string
  default     = "us-east1"
  nullable    = false
}

variable "vpc_name" {
  description = "Name of the base VPC."
  type        = string
  default     = ""
}

variable "subnet_cidr" {
  description = "IPv4 CIDR range for the subnet."
  type        = string
  default     = "10.10.0.0/24"
}