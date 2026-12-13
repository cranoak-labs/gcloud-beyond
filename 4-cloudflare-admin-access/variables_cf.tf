variable "project_id" {
  description = "Google Cloud project used by the provider."
  type        = string
  default     = "cranoak-share-platform"
  nullable    = false
}

variable "state_bucket" {
  description = "GCS bucket containing the k3s-test-cluster OpenTofu state."
  type        = string
  default     = "cranoak-org-tofu-state"
}

variable "region" {
  description = "Google Cloud region of the cluster subnet."
  type        = string
  default     = "us-east1"
  nullable    = false
}

variable "ssh_user" {
  description = "Linux username Ansible uses to connect to the VM."
  type        = string
  default     = "rocky"

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.ssh_user))
    error_message = "The SSH user must be a lowercase Linux username containing only letters, digits, underscores, and hyphens."
  }
}

variable "private_key_path" {
  description = "Private SSH key path used by Ansible to connect to the VM."
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "cloudflare_api_token" {
  description = "Cloudflare API token with permissions: Account > Cloudflare Tunnel > Edit, Account > Cloudflare One Connector: cloudflared > Edit, Account > Access: Apps and Policies > Edit, Zone > DNS > Edit (scoped to the cranoak.org zone). Set via TF_VAR_cloudflare_api_token (see ~/.cloudflared/dave-terraform-token.sh), never a literal default."
  type        = string
  sensitive   = true
}

variable "cloudflare_domain" {
  description = "Cloudflare zone (domain) this cluster's admin UIs are published under. zone_id and account_id are looked up from this at plan time (see data.cloudflare_zone.domain in main_cf.tf)."
  type        = string
  default     = "cranoak.org"
}

variable "cluster_name" {
  description = "Short name used to label the Cloudflare Tunnel, Access policy, and Access applications for this cluster."
  type        = string
  default     = "gcloud-k3s"
}

variable "cloudflare_access_allowed_emails" {
  description = "Email addresses allowed through the shared Cloudflare Access policy guarding argocd-admin/grafana-admin/headlamp-admin.cranoak.org. No default - supply via a gitignored tfvars file or TF_VAR_cloudflare_access_allowed_emails."
  type        = list(string)
}
