# Provider configuration lives in the calling root module
# (../../oci-shared-network/main.tf), not here — reusable child modules
# inherit the provider from their caller.

#
# ───────────────────────────────────────────────────────────────
# VCN
# ───────────────────────────────────────────────────────────────
resource "oci_core_vcn" "shared" {
  cidr_block     = local.vpc_cidr
  compartment_id = local.target_compartment_ocid
  display_name   = local.name
  # OCI dns_label must be 1-15 alphanumeric characters; local.name can exceed
  # that, so derive a safely truncated label instead of using it verbatim.
  dns_label = substr(replace(local.name, "-", ""), 0, 15)

  freeform_tags = merge(local.tags, { Role = "vcn" })
}

#
# ───────────────────────────────────────────────────────────────
# Internet Gateway
# ───────────────────────────────────────────────────────────────
resource "oci_core_internet_gateway" "igw" {
  compartment_id = local.target_compartment_ocid
  display_name   = "${local.name}-igw"
  vcn_id         = oci_core_vcn.shared.id

  freeform_tags = merge(local.tags, { Role = "internet-gateway" })
}

#
# ───────────────────────────────────────────────────────────────
# Default Route Table
# ───────────────────────────────────────────────────────────────
resource "oci_core_default_route_table" "default" {
  manage_default_resource_id = oci_core_vcn.shared.default_route_table_id
  display_name               = "${local.name}-rt"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.igw.id
  }

  freeform_tags = merge(local.tags, { Role = "route-table" })
}

#
# ───────────────────────────────────────────────────────────────
# Public Subnets (Always Free → 1, Paid → N)
# ───────────────────────────────────────────────────────────────
resource "oci_core_subnet" "public" {
  count = length(local.public_subnets)

  cidr_block   = local.public_subnets[count.index]
  display_name = "${local.name}-public-${count.index + 1}"
  dns_label    = "pub${count.index + 1}"

  compartment_id    = local.target_compartment_ocid
  vcn_id            = oci_core_vcn.shared.id
  route_table_id    = oci_core_vcn.shared.default_route_table_id
  dhcp_options_id   = oci_core_vcn.shared.default_dhcp_options_id
  security_list_ids = [oci_core_vcn.shared.default_security_list_id]

  freeform_tags = merge(
    local.tags,
    {
      Role       = "subnet-public"
      SubnetType = "public"
      Index      = tostring(count.index + 1)
    }
  )
}

# ───────────────────────────────────────────────────────────────
# OCI Bastion Service (Zero‑Trust SSH)
# Example using OCI IAM https://osamaoracle.com/2026/08/06/oci-bastion-service-zero-trust-ssh-access-to-private-resources-with-terraform/
# ───────────────────────────────────────────────────────────────
resource "oci_bastion_bastion" "shared" {
  bastion_type     = "STANDARD"
  name             = "${local.name}-bastion"
  target_subnet_id = oci_core_subnet.public[0].id
  compartment_id   = local.target_compartment_ocid
  # Only allow session creation from these source IPs
  client_cidr_block_allow_list = [var.my_ip]


  freeform_tags = merge(local.tags, { Role = "bastion" })
}

#### COMMENTED OUT FOR Always Free Teir
#
# ───────────────────────────────────────────────────────────────
# Private Subnets (Always Free → 0, Paid → N)
# ───────────────────────────────────────────────────────────────
# resource "oci_core_subnet" "private" {
#   count = length(local.private_subnets)

#   cidr_block   = local.private_subnets[count.index]
#   display_name = "${local.name}-private-${count.index + 1}"
#   dns_label    = "priv${count.index + 1}"

#   compartment_id    = local.target_compartment_ocid
#   vcn_id            = oci_core_vcn.shared.id
#   route_table_id    = oci_core_vcn.shared.default_route_table_id
#   dhcp_options_id   = oci_core_vcn.shared.default_dhcp_options_id
#   security_list_ids = [oci_core_vcn.shared.default_security_list_id]

#   freeform_tags = merge(
#     local.tags,
#     {
#       Role       = "subnet-private"
#       SubnetType = "private"
#       Index      = tostring(count.index + 1)
#     }
#   )
# }
