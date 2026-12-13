###############################################
# Network outputs
###############################################

output "vcn_id" {
  description = "VCN ID."
  value       = module.network.vcn_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs in creation order."
  value       = module.network.public_subnet_ids
}

output "bastion_id" {
  description = "OCI Bastion OCID — used by bastion-connect.sh to create Managed SSH sessions."
  value       = module.network.bastion_id
}

output "network_tags" {
  value = module.network.network_tags
}

###############################################
# Cluster outputs
###############################################

output "control_plane_public_ips" {
  description = "Public IP of the k3s control-plane node"
  value       = module.cluster.control_plane_public_ips
}

output "control_plane_private_ips" {
  description = "Private IP of the k3s control-plane node"
  value       = module.cluster.control_plane_private_ips
}

output "control_plane_hostnames" {
  description = "Hostname assigned to the k3s control-plane node"
  value       = module.cluster.control_plane_hostnames
}

output "node_roles" {
  value = module.cluster.node_roles
}

output "subnet_id" {
  description = "Subnet ID used for Kubernetes nodes"
  value       = module.cluster.subnet_id
}

output "node_count" {
  value = module.cluster.node_count
}

###############################################
# Cloudflare Tunnel outputs
###############################################

output "cloudflare_tunnel_hostname" {
  description = "Public hostname that reaches the k3s API server through Cloudflare Tunnel"
  value       = module.cloudflare_tunnel.cloudflare_tunnel_hostname
}

output "cloudflare_tunnel_id" {
  description = "ID of the Cloudflare Tunnel fronting the k3s API server"
  value       = module.cloudflare_tunnel.cloudflare_tunnel_id
}

###############################################
# Cloudflare Headlamp Tunnel outputs
###############################################

output "cloudflare_headlamp_tunnel_hostname" {
  description = "Public hostname that reaches the Headlamp UI through Cloudflare Tunnel"
  value       = module.cloudflare_headlamp_tunnel.cloudflare_tunnel_hostname
}

output "cloudflare_headlamp_tunnel_id" {
  description = "ID of the Cloudflare Tunnel fronting Headlamp"
  value       = module.cloudflare_headlamp_tunnel.cloudflare_tunnel_id
}

