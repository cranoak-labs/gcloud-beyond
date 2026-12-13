[control_plane]
${control_plane_name} ansible_host=${control_plane_public_ip} node_hostname=${control_plane_name} node_private_ip=${control_plane_private_ip} node_private_cidr=${control_plane_private_cidr} node_admin_user=${ssh_user} ansible_user=${ssh_user} ansible_ssh_private_key_file=${ssh_private_key_path} ansible_ssh_common_args='-o StrictHostKeyChecking=accept-new'

[kube_cluster:children]
control_plane
