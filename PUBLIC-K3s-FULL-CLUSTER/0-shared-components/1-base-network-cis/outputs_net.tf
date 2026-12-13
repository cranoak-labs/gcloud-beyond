output "vpc_name" {
  value = module.base_network.vpc_name
}

output "vpc_id" {
  value = module.base_network.vpc_id
}

output "subnet_name" {
  value = module.base_network.subnet_name
}

output "subnet_id" {
  value = module.base_network.subnet_id
}

# output "public_ip" {
#   value = local.vm_public_ip
# }

# output "instance_name" {
#   value = one(module.compute[*].instance_name)
# }

# output "public_url" {
#   description = "Public HTTP URL for NGINX when the VM is enabled."
#   value       = local.vm_public_ip == null ? null : "http://${local.vm_public_ip}/"
# }

# output "ssh_command" {
#   description = "SSH command when SSH is configured. Replace /path/to/private-key with your local private key path."
#   value = local.vm_public_ip == null || var.public_key_path == null || var.my_ip == null ? null : format(
#     "ssh -i /path/to/private-key -- '%s@%s'",
#     replace(var.ssh_user, "'", "'\\''"),
#     local.vm_public_ip,
#   )
# }