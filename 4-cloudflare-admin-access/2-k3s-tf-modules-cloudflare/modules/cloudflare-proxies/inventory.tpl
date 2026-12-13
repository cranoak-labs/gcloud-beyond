[control_plane]
${control_plane_hostname} ansible_host=${control_plane_public_ip} cloudflare_tunnel_token=${jsonencode(cloudflare_tunnel_token)} ansible_user=${ssh_user} ansible_ssh_private_key_file=${ssh_private_key_path} ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'

[kube_cluster:children]
control_plane
