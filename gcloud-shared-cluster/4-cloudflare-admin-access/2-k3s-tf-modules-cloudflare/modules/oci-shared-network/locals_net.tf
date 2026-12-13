
# ; VM.Standard.A1.Flex is expected to work during trial;
# VM.GPU.A10.1 is called out as quota-blocked on a default trial unless the account is upgraded to Pay As You Go
locals {
  #
  # ───────────────────────────────────────────────────────────────
  # Metadata tags (used for discovery in downstream modules)
  # ───────────────────────────────────────────────────────────────
  tags = {
    Env     = var.env
    Repo    = var.repo
    Project = var.project
  }

  #
  # ───────────────────────────────────────────────────────────────
  # Network naming
  # ───────────────────────────────────────────────────────────────
  name                    = "${var.project}-vcn"
  target_compartment_ocid = coalesce(var.compartment_ocid, var.tenancy_ocid)

  #
  # ───────────────────────────────────────────────────────────────
  # Network CIDRs (Always Free → 1 public, 0 private by default)
  # ───────────────────────────────────────────────────────────────
  vpc_cidr            = var.vcn_cidr
  all_public_subnets  = var.all_public_subnets
  all_private_subnets = var.all_private_subnets

  #
  # ───────────────────────────────────────────────────────────────
  # Subnet slicing (Always Free → 1 public, 0 private; paid → N)
  # ───────────────────────────────────────────────────────────────
  public_subnets  = slice(local.all_public_subnets, 0, var.public_subnet_count)
  private_subnets = slice(local.all_private_subnets, 0, var.private_subnet_count)
}
