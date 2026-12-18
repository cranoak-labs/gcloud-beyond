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

output "wireguard_firewall_rule" {
  description = "Name of the GCP firewall rule opening the WireGuard UDP port - import this if a future stage needs to reference or re-verify it."
  value       = google_compute_firewall.allow_wireguard.name
}

output "wireguard_endpoint" {
  description = "host:port to put in a client's [Peer] Endpoint - combines this VM's current public IP with the configured WireGuard port."
  value       = "${data.google_compute_instance.control_plane.network_interface[0].access_config[0].nat_ip}:${var.wireguard_listen_port}"
}
