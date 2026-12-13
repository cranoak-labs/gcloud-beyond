# Public routes for the vLLM/Ollama endpoints (ollama.cranoak.org,
# vllm.cranoak.org), reusing the single shared Cloudflare Tunnel + Cilium
# Gateway already built by 4-cloudflare-admin-access - no new tunnel, no new
# DNS record needed (the existing *.cranoak.org wildcard already routes
# everything to that Gateway; only a new HTTPRoute per hostname is needed).
#
# Unlike the admin UIs (argocd/grafana/headlamp-admin), these are meant for
# API/tool clients (e.g. VS Code's model picker), not a human in a browser -
# so instead of interactive Cloudflare Access, they're protected by a WAF
# custom rule requiring a Bearer API key.
#
# Split into two rulesets (not one), per Cloudflare's own ruleset model:
# - llm_api_key_guard (kind = "custom"): holds the actual rule. Freely
#   creatable - not subject to the one-per-zone-per-phase limit below.
# - zone_custom_firewall_entrypoint (kind = "zone", phase =
#   "http_request_firewall_custom"): Cloudflare allows only ONE such
#   ruleset per zone - this is that single entry point, and it only ever
#   contains `execute` rules dispatching to `custom`-kind rulesets like
#   the one above. Any future WAF rule for this zone should be its own
#   `kind = "custom"` ruleset plus one more `execute` rule appended here,
#   never a second `kind = "zone"` ruleset (see
# github.com/cloudflare/terraform-provider-cloudflare/issues/5599).
#
# If a zone-kind http_request_firewall_custom entry point already exists
# for this zone from elsewhere, this resource will conflict - import it
# instead (`tofu import cloudflare_ruleset.zone_custom_firewall_entrypoint
# <zone_id>/<ruleset_id>`) and add the execute rule to its existing
# `rules` list rather than letting Terraform create a second one.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 8.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.5.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }

  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/cloudflare-mcp-waf"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

data "terraform_remote_state" "k3s_cluster" {
  backend = "gcs"
  config = {
    bucket = var.state_bucket
    prefix = "0-shared-platform-project/k3s-test-cluster"
  }
}

data "terraform_remote_state" "cloudflare_admin" {
  backend = "gcs"
  config = {
    bucket = var.state_bucket
    prefix = "0-shared-platform-project/cloudflare-admin-access"
  }
}

locals {
  cluster          = data.terraform_remote_state.k3s_cluster.outputs
  cloudflare_admin = data.terraform_remote_state.cloudflare_admin.outputs

  # Services already deployed by 5-vllm/ansible/roles/llm_install. Kept as
  # a local, not a variable, same rationale as 4-cloudflare-admin-access's
  # admin_apps: specific to what's already running, not meant to vary per
  # `tofu apply`.
  llm_apps = {
    ollama = {
      hostname     = "ollama.${var.cloudflare_domain}"
      service_name = "ollama"
      namespace    = "llm"
      port         = 11434
    }
    vllm = {
      hostname     = "vllm.${var.cloudflare_domain}"
      service_name = "vllm"
      namespace    = "llm"
      port         = 8000
    }
  }

  llm_api_key_expression = "(http.host in {${join(" ", [for a in local.llm_apps : "\"${a.hostname}\""])}}) and not any(http.request.headers[\"authorization\"][*] eq \"Bearer ${var.llm_api_key}\")"
}

data "google_compute_instance" "control_plane" {
  project = local.cluster.project_id
  zone    = local.cluster.zone
  name    = local.cluster.instance_name
}

data "google_compute_subnetwork" "base" {
  project = local.cluster.project_id
  region  = var.region
  name    = local.cluster.subnet_name
}

resource "local_file" "ansible_inventory" {
  filename = "${path.module}/inventory.ini"
  content = templatefile("${path.module}/inventory.tpl", {
    control_plane_name         = data.google_compute_instance.control_plane.name
    control_plane_public_ip    = data.google_compute_instance.control_plane.network_interface[0].access_config[0].nat_ip
    control_plane_private_ip   = data.google_compute_instance.control_plane.network_interface[0].network_ip
    control_plane_private_cidr = data.google_compute_subnetwork.base.ip_cidr_range
    ssh_user                   = var.ssh_user
    ssh_private_key_path       = pathexpand(var.private_key_path)
  })
  file_permission = "0600"

  lifecycle {
    precondition {
      condition     = data.google_compute_instance.control_plane.current_status == "RUNNING"
      error_message = "The control-plane VM must be RUNNING to have a public IP. Resume or start it, then re-run tofu apply."
    }
  }
}

# Non-secret host_vars companion (Ansible merges every file under
# host_vars/<hostname>/) - reuses the same Gateway the admin UIs attach to,
# read from cloudflare-admin-access's own outputs instead of duplicating
# the gateway name/namespace constants here.
resource "local_file" "llm_apps_host_vars" {
  filename = "${path.module}/ansible/host_vars/${data.google_compute_instance.control_plane.name}/llm-apps.yml"

  content = yamlencode({
    cloudflare_admin_gateway_name      = local.cloudflare_admin.cloudflare_admin_gateway_name
    cloudflare_admin_gateway_namespace = local.cloudflare_admin.cloudflare_admin_gateway_namespace
    llm_apps                           = local.llm_apps
  })
}

resource "cloudflare_ruleset" "llm_api_key_guard" {
  zone_id     = local.cloudflare_admin.cloudflare_zone_id
  name        = "${var.cluster_name}-llm-api-key"
  description = "Require a Bearer API key for the public LLM endpoints (ollama/vllm) - no interactive Access login, for VS Code / API clients."
  kind        = "custom"
  phase       = "http_request_firewall_custom"

  rules = [
    {
      ref         = "block_unauthorized_llm_requests"
      description = "Require Bearer API key for ollama and vllm subdomains"
      enabled     = true
      action      = var.llm_waf_action
      expression  = local.llm_api_key_expression

      action_parameters = {
        response = {
          status_code  = 403
          content_type = "application/json"
          content      = jsonencode({ error = "Unauthorized: missing or invalid API key" })
        }
      }
    }
  ]

  lifecycle {
    precondition {
      condition     = length(local.llm_apps) > 0
      error_message = "local.llm_apps is empty - the http.host set would be invalid."
    }
  }
}

# Singleton zone entry point for this phase (see the file header comment) -
# dispatches to llm_api_key_guard above via a single `execute` rule. If
# this zone already has one (from elsewhere), import it instead of letting
# Terraform create a second one.
resource "cloudflare_ruleset" "zone_custom_firewall_entrypoint" {
  zone_id     = local.cloudflare_admin.cloudflare_zone_id
  name        = "Zone entry point for custom rules"
  description = "Deploys the ${var.cluster_name} custom rulesets"
  kind        = "zone"
  phase       = "http_request_firewall_custom"

  depends_on = [cloudflare_ruleset.llm_api_key_guard]

  rules = [
    {
      ref         = "execute_llm_api_key_guard"
      description = "Execute the LLM API key guard ruleset"
      enabled     = true
      expression  = "true"
      action      = "execute"
      action_parameters = {
        id = cloudflare_ruleset.llm_api_key_guard.id
      }
    }
  ]
}
