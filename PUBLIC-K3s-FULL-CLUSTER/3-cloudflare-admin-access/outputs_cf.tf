output "instance_name" {
  value = data.google_compute_instance.control_plane.name
}

output "zone" {
  value = data.google_compute_instance.control_plane.zone
}

output "public_ip" {
  value = data.google_compute_instance.control_plane.network_interface[0].access_config[0].nat_ip
}

output "private_ip" {
  value = data.google_compute_instance.control_plane.network_interface[0].network_ip
}

output "inventory_file" {
  value = local_file.ansible_inventory.filename
}

output "cloudflare_zone_id" {
  description = "Resolved from data.cloudflare_zone.domain - zone_id for var.cloudflare_domain."
  value       = local.cloudflare_zone_id
}

output "cloudflare_account_id" {
  description = "Resolved from data.cloudflare_zone.domain - account_id owning var.cloudflare_domain."
  value       = local.cloudflare_account_id
}

output "cloudflare_zone_status" {
  description = "Sanity check: should be \"active\" for a zone already live on Cloudflare."
  value       = data.cloudflare_zone.domain.status
}

output "cloudflare_admin_tunnel_id" {
  description = "ID of the single Cloudflare Tunnel fronting argocd/grafana/headlamp-admin."
  value       = cloudflare_zero_trust_tunnel_cloudflared.admin.id
}

output "cloudflare_admin_hostnames" {
  description = "Public hostnames for each admin UI, protected by their own Access application sharing one allow-policy."
  value       = { for k, v in local.admin_apps : k => v.hostname }
}

output "cloudflare_admin_tunnel_host_vars_file" {
  description = "Ansible host_vars file carrying the tunnel token, consumed by the cloudflared_admin_tunnel role."
  value       = local_file.cloudflare_admin_tunnel_host_vars.filename
}

output "cloudflare_admin_gateway_name" {
  description = "Name of the shared Cilium Gateway every HTTPRoute (admin UIs and beyond) attaches to - created by the cilium_gateway_api Ansible role, not Terraform."
  value       = local.gateway_name
}

output "cloudflare_admin_gateway_namespace" {
  description = "Namespace of the shared Cilium Gateway named by cloudflare_admin_gateway_name."
  value       = local.gateway_namespace
}
