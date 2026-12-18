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

output "grafana_cloud_prometheus_remote_write_endpoint" {
  description = "Hosted Prometheus remote_write endpoint for this stack - not a secret, goes straight into ansible/group_vars/kube_cluster/vars.yml."
  value       = data.grafana_cloud_stack.this.prometheus_remote_write_endpoint
}

output "grafana_cloud_prometheus_username" {
  description = "Hosted Prometheus instance/user ID - used as the basic-auth username, not a secret."
  value       = data.grafana_cloud_stack.this.prometheus_user_id
}

output "grafana_cloud_logs_url" {
  description = "Hosted Loki base URL for this stack - not a secret. Ansible appends /loki/api/v1/push to it."
  value       = data.grafana_cloud_stack.this.logs_url
}

output "grafana_cloud_logs_username" {
  description = "Hosted Loki instance/user ID - used as the basic-auth username, not a secret."
  value       = data.grafana_cloud_stack.this.logs_user_id
}

output "grafana_cloud_access_policy_token" {
  description = "Scoped (metrics:write, logs:write only) push token for the k8s-monitoring collector. Sensitive - never write this to a file; pull it with 'tofu output -raw grafana_cloud_access_policy_token' and store it in ansible/group_vars/kube_cluster/vault.yml via ansible-vault (see ../README.md)."
  value       = grafana_cloud_access_policy_token.k8s_monitoring.token
  sensitive   = true
}
