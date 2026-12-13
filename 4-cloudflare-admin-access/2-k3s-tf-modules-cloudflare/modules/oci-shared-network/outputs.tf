output "vcn_id" {
  description = "VCN ID for downstream OpenTofu modules."
  value       = oci_core_vcn.shared.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs in creation order."
  value       = [for subnet in oci_core_subnet.public : subnet.id]
}

# output "private_subnet_ids" {
#   description = "Private subnet IDs in creation order."
#   value       = [for subnet in oci_core_subnet.private : subnet.id]
# }

output "network_tags" {
  description = "Base freeform tags applied to shared network resources."
  value       = local.tags
}

output "public_subnet_tags" {
  description = "Per-subnet tag maps for downstream discovery."
  value       = [for subnet in oci_core_subnet.public : subnet.freeform_tags]
}

# output "private_subnet_tags" {
#   description = "Per-subnet tag maps for downstream discovery."
#   value       = [for subnet in oci_core_subnet.private : subnet.freeform_tags]
# }

output "bastion_id" {
  value = oci_bastion_bastion.shared.id
}
