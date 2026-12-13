output "instance_name" {
  value = data.google_compute_instance.control_plane.name
}

output "zone" {
  value = data.google_compute_instance.control_plane.zone
}

output "public_ip" {
  value = data.google_compute_instance.control_plane.network_interface[0].access_config[0].nat_ip
}

output "inventory_file" {
  value = local_file.ansible_inventory.filename
}

output "llm_hostnames" {
  description = "Public hostnames for the LLM endpoints, protected by the Bearer API key WAF rule instead of interactive Access."
  value       = { for k, v in local.llm_apps : k => v.hostname }
}

output "llm_api_key_guard_ruleset_id" {
  description = "ID of the kind=\"custom\" ruleset holding the actual Bearer-key rule."
  value       = cloudflare_ruleset.llm_api_key_guard.id
}

output "zone_custom_firewall_entrypoint_ruleset_id" {
  description = "ID of the singleton kind=\"zone\" http_request_firewall_custom entry point. If a future stage needs its own WAF rule, import this ruleset rather than creating a second kind=\"zone\" one for this phase."
  value       = cloudflare_ruleset.zone_custom_firewall_entrypoint.id
}
