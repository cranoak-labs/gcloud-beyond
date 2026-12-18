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

variable "cluster_name" {
  description = "Short name used to label the Grafana Cloud access policy/token for this cluster."
  type        = string
  default     = "gcloud-k3s"
}

variable "grafana_cloud_access_policy_token" {
  description = "Bootstrap token Terraform uses to call the Grafana Cloud API - create it by hand in the Grafana Cloud UI (Administration > Users and access > Access Policies) with accesspolicies:read/write/delete scope on the \"org\" realm. Set via TF_VAR_grafana_cloud_access_policy_token - add it to ~/.cloudflared/gcloud-tunnels.sh alongside the other TF_VAR_* secrets, never a literal default."
  type        = string
  sensitive   = true
}

variable "grafana_cloud_org_slug" {
  description = "Your Grafana Cloud organization slug (Administration > General, or the subdomain before \".grafana.net\" in the org-level URLs). Not a secret, but has no sensible repo-wide default - set via TF_VAR_grafana_cloud_org_slug."
  type        = string
}

variable "grafana_cloud_stack_slug" {
  description = "Slug of the existing Grafana Cloud stack created via the \"Monitor Kubernetes\" onboarding flow (see ../grafana-cloud.md) - Terraform looks this stack up, it does not create it. Set via TF_VAR_grafana_cloud_stack_slug."
  type        = string
}

variable "grafana_cloud_region" {
  description = "Region the Grafana Cloud Access Policy API is deployed in (not the stack's region_slug) - e.g. \"prod-us-east-0\", shown in the Access Policies page's region selector. Set via TF_VAR_grafana_cloud_region."
  type        = string
}
