locals {
  vm_public_ip = one(module.compute[*].public_ip)
}

output "project_id" {
  value = var.project_id
}

output "zone" {
  value = coalesce(var.zone, "${var.region}-b")
}

output "vpc_name" {
  value = data.terraform_remote_state.base_network.outputs.vpc_name
}

output "vpc_id" {
  value = data.terraform_remote_state.base_network.outputs.vpc_id
}

output "subnet_name" {
  value = data.terraform_remote_state.base_network.outputs.subnet_name
}

output "subnet_id" {
  value = data.terraform_remote_state.base_network.outputs.subnet_id
}

output "public_ip" {
  value = local.vm_public_ip
}

output "private_ip" {
  value = one(module.compute[*].private_ip)
}

output "instance_name" {
  value = one(module.compute[*].instance_name)
}

output "inventory_file" {
  value = one(local_file.ansible_inventory[*].filename)
}
