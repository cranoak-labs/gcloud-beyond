
# ; VM.Standard.A1.Flex is expected to work during trial;
# VM.GPU.A10.1 is called out as quota-blocked on a default trial unless the account is upgraded to Pay As You Go


locals {
  tags = {
    Env     = var.env
    Repo    = var.repo
    Project = var.project
  }
  control_plane_name       = var.control_plane_name
  control_plane_hostname   = var.control_plane_hostname
  target_compartment_ocid  = coalesce(var.compartment_ocid, var.tenancy_ocid)
  network_compartment_ocid = coalesce(var.network_compartment_ocid, var.compartment_ocid, var.tenancy_ocid)
  user_data_file           = startswith(var.user_data_file, "/") ? var.user_data_file : "${path.module}/${var.user_data_file}"

  cluster_name        = var.cluster_name
  cluster_environment = var.cluster_environment
}
