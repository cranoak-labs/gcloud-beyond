locals {
  cluster_name            = var.cluster_name
  control_plane_hostname  = data.terraform_remote_state.k3s.outputs.control_plane_hostnames[0]
  control_plane_public_ip = data.terraform_remote_state.k3s.outputs.control_plane_public_ips[0]
}
