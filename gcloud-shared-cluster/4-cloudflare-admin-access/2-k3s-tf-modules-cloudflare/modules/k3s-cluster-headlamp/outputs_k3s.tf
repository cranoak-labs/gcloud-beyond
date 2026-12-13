###############################################
# CONTROL PLANE OUTPUTS
###############################################

output "control_plane_public_ips" {
  description = "Public IP of the k3s control-plane node"
  value       = [oci_core_instance.control_plane.public_ip]
}

output "control_plane_private_ips" {
  description = "Private IP of the k3s control-plane node"
  value       = [oci_core_instance.control_plane.private_ip]
}

output "control_plane_hostnames" {
  description = "Hostname assigned to the k3s control-plane node"
  value       = [oci_core_instance.control_plane.display_name]
}

output "node_roles" {
  value = {
    control_plane = [oci_core_instance.control_plane.display_name]
  }
}

###############################################
# NETWORKING OUTPUTS
###############################################

output "subnet_id" {
  description = "Subnet ID used for Kubernetes nodes"
  value       = local.node_subnet_id
}

output "nsg_ids" {
  description = "Network Security Groups applied to nodes; empty because this module uses the shared VCN default security list"
  value       = []
}

###############################################
# KUBERNETES JOIN INFORMATION
###############################################

output "k3s_join_command" {
  description = "Join command output is not generated yet because agent registration is intentionally manual in this state file"
  value       = null
}

###############################################
# MODULE META
###############################################
output "node_count" {
  description = "Total number of nodes created"
  value       = 1
}
