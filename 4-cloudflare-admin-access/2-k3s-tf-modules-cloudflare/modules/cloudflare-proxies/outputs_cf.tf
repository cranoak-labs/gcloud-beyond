###############################################
# CLOUDFLARE TUNNEL OUTPUTS
###############################################
output "cloudflare_tunnel_hostname" {
  description = "Public hostname that reaches the k3s API server through Cloudflare Tunnel"
  value       = var.cloudflare_tunnel_hostname
}

output "cloudflare_tunnel_id" {
  description = "ID of the Cloudflare Tunnel fronting the k3s API server"
  value       = cloudflare_zero_trust_tunnel_cloudflared.k3s_api.id
}
