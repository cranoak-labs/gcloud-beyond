output "cloudflare_tunnel_hostname" {
  description = "Public hostname that reaches the Headlamp UI through Cloudflare Tunnel"
  value       = var.cloudflare_tunnel_hostname
}

output "cloudflare_tunnel_id" {
  description = "ID of the Cloudflare Tunnel fronting Headlamp"
  value       = cloudflare_zero_trust_tunnel_cloudflared.headlamp.id
}
