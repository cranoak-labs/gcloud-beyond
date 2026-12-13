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
