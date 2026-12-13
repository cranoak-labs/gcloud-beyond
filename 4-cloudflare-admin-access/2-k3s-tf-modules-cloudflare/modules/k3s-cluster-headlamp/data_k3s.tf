
data "oci_core_images" "ubuntu_2404" {
  for_each                 = toset([var.control_plane_shape])
  compartment_id           = var.tenancy_ocid
  shape                    = each.key
  operating_system         = var.operating_system
  operating_system_version = var.operating_system_version
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

data "oci_identity_availability_domain" "ad" {
  compartment_id = var.tenancy_ocid
  ad_number      = var.availability_domain_number
}

## Shared Network Components
#
# vcn_id/subnet_id can be passed in directly (e.g. by a root module that
# also owns the network, via module.network.vcn_id / .public_subnet_ids[0])
# for a correct, explicit dependency graph. When not provided (this
# module's own variables default to null), falls back to tag-based
# discovery via network_project/network_env — this is what lets this
# module keep working standalone against a separately-managed network.
#
# These data sources deliberately have no count/for_each: their value is
# "known after apply" whenever vcn_id/subnet_id come from a sibling module
# in the same root (the VCN doesn't exist yet at plan time on a from-scratch
# apply), and `count` requires a plan-time-known value — a plain data
# source does not, it's just deferred to apply. Every list-index access
# below is try()-guarded for the same reason: on a from-scratch composed
# apply, the tag search runs before the VCN/subnets exist and legitimately
# finds nothing, which is fine as long as the direct override wins first.

data "oci_core_vcns" "shared" {
  compartment_id = local.network_compartment_ocid
}

locals {
  shared_vcns = [
    for vcn in data.oci_core_vcns.shared.virtual_networks : vcn
    if lookup(vcn.freeform_tags, "Project", null) == var.network_project
    && lookup(vcn.freeform_tags, "Env", null) == var.network_env
    && lookup(vcn.freeform_tags, "Role", null) == "vcn"
  ]
  vcn_id = coalesce(var.vcn_id, try(local.shared_vcns[0].id, null))
}

data "oci_core_vcn" "shared" {
  vcn_id = local.vcn_id
}

### Public subnet:

data "oci_core_subnets" "public" {
  compartment_id = local.network_compartment_ocid
  vcn_id         = local.vcn_id
}

locals {
  public_subnets = [
    for subnet in data.oci_core_subnets.public.subnets : subnet
    if lookup(subnet.freeform_tags, "Project", null) == var.network_project
    && lookup(subnet.freeform_tags, "Env", null) == var.network_env
    && lookup(subnet.freeform_tags, "Role", null) == "subnet-public"
  ]
  public_subnet_id = try(local.public_subnets[0].id, null)
}

### Private subnet:

data "oci_core_subnets" "private" {
  compartment_id = local.network_compartment_ocid
  vcn_id         = local.vcn_id
}

locals {
  private_subnets = [
    for subnet in data.oci_core_subnets.private.subnets : subnet
    if lookup(subnet.freeform_tags, "Project", null) == var.network_project
    && lookup(subnet.freeform_tags, "Env", null) == var.network_env
    && lookup(subnet.freeform_tags, "Role", null) == "subnet-private"
  ]
  private_subnet_id = try(local.private_subnets[0].id, null)
  node_subnet_id    = coalesce(var.subnet_id, local.private_subnet_id, local.public_subnet_id)
}
