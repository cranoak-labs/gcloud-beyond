// Licensed under the Mozilla Public License v2.0

# Provider configuration lives in the calling root module
# (../../k3s-cluster-headlamp/main.tf), not here — reusable child modules
# inherit the provider from their caller.

# Restrict inbound SSH access.
# Set TF_VAR_my_ip, for example: export TF_VAR_my_ip=$(curl -s ifconfig.me)/32
resource "oci_core_default_security_list" "restrict_ssh" {
  manage_default_resource_id = data.oci_core_vcn.shared.default_security_list_id

  # lifecycle {
  #   prevent_destroy = true
  # }

  # Allow SSH only from your home IP
  ingress_security_rules {
    protocol = "6" # TCP
    source   = var.my_ip

    tcp_options {
      min = 22
      max = 22
    }
  }

  # Allow WireGuard only from your home IP
  ingress_security_rules {
    protocol = "17" # UDP
    source   = var.my_ip

    udp_options {
      min = 51820
      max = 51820
    }
  }

  # Allow all internal traffic (required for Kubernetes)
  # for restrictive ports see AWS example
  # subnet options. using subnet[0] 
  # ["10.1.21.0/24", "10.1.23.0/24", "10.1.25.0/24"]
  ingress_security_rules {
    protocol = "all"
    source   = "10.1.20.0/24"
  }

  # Allow all outbound traffic
  egress_security_rules {
    protocol    = "all"
    destination = "0.0.0.0/0"
  }
}


## OCI INSTANCE
resource "oci_core_instance" "control_plane" {
  availability_domain = data.oci_identity_availability_domain.ad.name
  compartment_id      = local.target_compartment_ocid

  display_name = local.control_plane_name
  shape        = var.control_plane_shape

  shape_config {
    ocpus         = var.control_plane_ocpus
    memory_in_gbs = var.control_plane_memory_gbs
  }
  create_vnic_details {
    subnet_id        = local.node_subnet_id
    assign_public_ip = true
  }


  metadata = {
    ssh_authorized_keys = trimspace(file(var.ssh_public_key_path))
    user_data = base64encode(templatefile(local.user_data_file, {
      hostname         = local.control_plane_hostname
      private_cidr     = var.private_cidr
      k3s_cluster_cidr = var.k3s_cluster_cidr
      k3s_service_cidr = var.k3s_service_cidr
      k3s_version      = var.k3s_version != null ? var.k3s_version : ""
    }))
  }

  source_details {
    source_type = "image"
    source_id   = coalesce(var.instance_image_ocid, data.oci_core_images.ubuntu_2404[var.control_plane_shape].images[0].id)
  }

  # Managed SSH bastion sessions require the Oracle Cloud Agent's "Bastion"
  # plugin, which is not enabled by default.
  agent_config {
    is_monitoring_disabled = false
    is_management_disabled = false

    plugins_config {
      name          = "Bastion"
      desired_state = "ENABLED"
    }
  }

  freeform_tags = {
    "Name"        = local.control_plane_name
    "Hostname"    = local.control_plane_hostname
    "Role"        = "control-plane"
    "Cluster"     = local.cluster_name
    "Environment" = local.cluster_environment
  }

  timeouts {
    create = "60m"
  }
}

## ansible integration
resource "local_file" "ansible_inventory" {
  filename = coalesce(var.ansible_inventory_path, "${path.module}/inventory.ini")

  content = templatefile("${path.module}/inventory.tpl", {
    control_plane_name         = oci_core_instance.control_plane.display_name
    control_plane_hostname     = local.control_plane_hostname
    control_plane_public_ip    = oci_core_instance.control_plane.public_ip
    control_plane_private_ip   = oci_core_instance.control_plane.private_ip
    control_plane_private_cidr = var.private_cidr
    ssh_user                   = var.ssh_user
    ssh_private_key_path       = var.ssh_private_key_path
    k3s_cluster_cidr           = var.k3s_cluster_cidr
    k3s_service_cidr           = var.k3s_service_cidr
    k3s_version                = var.k3s_version != null ? var.k3s_version : ""
  })
}
