# Cloudflare Tunnel for remote kubectl access to the k3s API server.
#
# This mirrors the pattern already used for OCI: Terraform/OpenTofu owns the
# account-level objects (tunnel, its remotely-managed ingress config, the DNS
# record, and the Access application/policy that gates who can use it).
# Ansible only installs `cloudflared` on the node and registers it as a
# systemd service using the tunnel token produced below - see the
# cloudflared_tunnel role (ansible/roles/cloudflared_tunnel) and
# ansible/cloudflare-tunnel.yml. The control-plane host/IP and tunnel token
# are supplied via the rendered inventory.ini (see inventory.tpl below).
#
# Because the tunnel's ingress uses a `tcp://` service (raw TCP passthrough),
# cloudflared never terminates TLS for Kubernetes API traffic - the client's
# kubectl still validates the k3s API server's own certificate end-to-end.

terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "k3s_api" {
  account_id = var.cloudflare_account_id
  name       = "${local.cluster_name}-api"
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

# Renders the Ansible inventory used by ansible/cloudflare-tunnel.yml,
# pointing at the control-plane node from the k3s-cluster-headlamp state
# and carrying the connector token issued above.
resource "local_file" "ansible_inventory" {
  filename = "${path.module}/inventory.ini"

  content = templatefile("${path.module}/inventory.tpl", {
    control_plane_hostname  = local.control_plane_hostname
    control_plane_public_ip = local.control_plane_public_ip
    ssh_user                = var.ssh_user
    ssh_private_key_path    = var.ssh_private_key_path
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
  name       = "${local.cluster_name}-api-allow"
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
  name    = "${local.cluster_name}-api"
  type    = "self_hosted"

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.k3s_api_allow.id
      precedence = 1
    }
  ]
}
