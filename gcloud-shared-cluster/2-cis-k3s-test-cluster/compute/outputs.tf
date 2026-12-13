output "public_ip" {
  value = google_compute_instance.k3s_vm.network_interface[0].access_config[0].nat_ip
}

output "instance_name" {
  value = google_compute_instance.k3s_vm.name
}

output "private_ip" {
  value = google_compute_instance.k3s_vm.network_interface[0].network_ip
}

output "image" {
  value = google_compute_instance.k3s_vm.boot_disk[0].initialize_params[0].image
}
