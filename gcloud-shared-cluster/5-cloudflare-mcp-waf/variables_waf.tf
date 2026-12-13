variable "project_id" {
  description = "Google Cloud project used by the provider."
  type        = string
  default     = "cranoak-share-platform"
  nullable    = false
}

variable "state_bucket" {
  description = "GCS bucket containing the k3s-test-cluster and cloudflare-admin-access OpenTofu state."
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
  description = "Cloudflare API token - same one used by 4-cloudflare-admin-access (see ~/.cloudflared/gcloud-tunnels.sh). Set via TF_VAR_cloudflare_api_token, never a literal default."
  type        = string
  sensitive   = true
}

variable "llm_api_key" {
  description = "Bearer API key required in the Authorization header for the public ollama/vllm hostnames. Set via TF_VAR_llm_api_key - add it to ~/.cloudflared/gcloud-tunnels.sh alongside cloudflare_api_token, never a literal default."
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9._~+/=-]{16,}$", var.llm_api_key))
    error_message = "llm_api_key must be 16+ URL-safe characters - no quotes, spaces, or backslashes, which would break the rule expression."
  }
}

variable "llm_waf_action" {
  description = "Action the llm_api_key_guard rule takes on a mismatched/missing Bearer key. Start with \"log\" (apply, hit both hostnames with and without the key, confirm the matches in Security Events), then switch to \"block\" once confirmed."
  type        = string
  default     = "log"

  validation {
    condition     = contains(["log", "block"], var.llm_waf_action)
    error_message = "llm_waf_action must be \"log\" or \"block\"."
  }
}

variable "cluster_name" {
  description = "Short name used to label Cloudflare resources for this cluster - matches 4-cloudflare-admin-access's var.cluster_name."
  type        = string
  default     = "gcloud-k3s"
}

variable "cloudflare_domain" {
  description = "Cloudflare zone (domain) this cluster's hostnames are published under - matches 4-cloudflare-admin-access's var.cloudflare_domain."
  type        = string
  default     = "cranoak.org"
}
