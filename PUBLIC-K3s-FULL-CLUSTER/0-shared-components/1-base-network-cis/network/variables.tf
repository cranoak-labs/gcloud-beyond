variable "region" {
  description = "Google Cloud region for the subnet."
  type        = string
}

variable "vpc_name" {
  description = "Name of the base VPC."
  type        = string
}

variable "subnet_cidr" {
  description = "IPv4 CIDR range for the public subnet."
  type        = string
}
