[control_plane]
${control_plane_name} ansible_host=${control_plane_public_ip} node_public_ip=${control_plane_public_ip} node_hostname=${jsonencode(control_plane_hostname)} node_private_ip=${control_plane_private_ip} node_private_cidr=${control_plane_private_cidr} k3s_cluster_cidr=${jsonencode(k3s_cluster_cidr)} k3s_service_cidr=${jsonencode(k3s_service_cidr)} k3s_version=${jsonencode(k3s_version)} ansible_user=${ssh_user} ansible_ssh_private_key_file=${ssh_private_key_path} ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'

[kube_cluster:children]
control_plane
