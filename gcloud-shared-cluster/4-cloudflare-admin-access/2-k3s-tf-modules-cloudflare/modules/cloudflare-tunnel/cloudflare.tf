# Cloudflare Tunnel for remote kubectl access to the k3s API server.
#
# Mirrors the already-tested pattern from
# PUBLIC_RELEASE_CKA_Zero_Trust/3-cloudflare-kubectl-proxy/cloudflare-proxies,
# simplified: that version was a *separate* Terraform state reading the
# cluster's outputs via terraform_remote_state (because it predated the
# single-root redesign). Here, control_plane_hostname/control_plane_public_ip
# are passed in directly as module inputs from the same root's
# module.cluster outputs - no cross-state lookup needed.
#
# Terraform/OpenTofu owns the account-level objects (tunnel, its
# remotely-managed ingress config, the DNS record, and the Access
# application/policy that gates who can use it). Ansible only installs
# `cloudflared` on the node and registers it as a systemd service using the
# tunnel token produced here - see ansible/roles/cloudflared_tunnel and
# ansible/cloudflare-tunnel.yml.
#
# Because the tunnel's ingress uses a `tcp://` service (raw TCP passthrough),
# cloudflared never terminates TLS for Kubernetes API traffic - the client's
# kubectl still validates the k3s API server's own certificate end-to-end.

resource "cloudflare_zero_trust_tunnel_cloudflared" "k3s_api" {
  account_id = var.cloudflare_account_id
  name       = "${var.cluster_name}-api"
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "k3s_api" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.k3s_api.id

  config = {
    ingress = [
      {
        hostname = var.cloudflare_tunnel_hostname
        service  = "tcp://127.0.0.1:6443"
      },
      {
        service = "http_status:404"
      }
    ]
  }
}

# cloudflared on the node authenticates and pulls the ingress config above
# using this token - no config.yml or credentials file needs to live on disk.
data "cloudflare_zero_trust_tunnel_cloudflared_token" "k3s_api" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.k3s_api.id
}

# Written to ansible/host_vars/<control_plane_hostname>.yml (not into
# inventory.ini) so this module stays decoupled from the cluster module's
# inventory rendering - Ansible auto-merges host_vars files matching the
# inventory hostname, no explicit include needed.
resource "local_file" "cloudflare_tunnel_host_vars" {
  filename        = var.ansible_host_vars_path
  file_permission = "0600"

  content = yamlencode({
    cloudflare_tunnel_token = data.cloudflare_zero_trust_tunnel_cloudflared_token.k3s_api.token
  })
}

resource "cloudflare_dns_record" "k3s_api_tunnel" {
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_tunnel_hostname
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.k3s_api.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}

resource "cloudflare_zero_trust_access_policy" "k3s_api_allow" {
  account_id = var.cloudflare_account_id
  name       = "${var.cluster_name}-api-allow"
  decision   = "allow"

  include = [
    for email in var.cloudflare_access_allowed_emails : {
      email = {
        email = email
      }
    }
  ]
}

resource "cloudflare_zero_trust_access_application" "k3s_api" {
  zone_id = var.cloudflare_zone_id
  domain  = var.cloudflare_tunnel_hostname
  name    = "${var.cluster_name}-api"
  type    = "self_hosted"

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.k3s_api_allow.id
      precedence = 1
    }
  ]
}
