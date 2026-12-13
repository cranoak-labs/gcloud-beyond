# Cloudflare Tunnel publishing the Headlamp web UI at
# k8admin.cranoaklabs.org, per the "Option A: Cloudflare Tunnel + Access
# email PIN (recommended first)" design in
# PUBLIC_RELEASE_CKA_Zero_Trust/3-cloudflare-kubectl-proxy/cloudflare-proxies/CLOUDFLARE_REFACTOR.md.
#
# This is a *second*, independent Cloudflare Tunnel from
# modules/cloudflare-tunnel (the k3s API tunnel) — different ingress
# target, different hostname, separate Access application/policy. Both
# tunnels can run side by side.
#
# Key difference from the API tunnel: cloudflared for Headlamp runs
# *inside the cluster* (a Kubernetes Deployment, applied by
# ansible/roles/headlamp_cloudflare_tunnel), not as a systemd service on
# the host — its ingress target is the in-cluster ClusterIP service
# (http://headlamp.kube-system.svc.cluster.local:80), which is only
# reachable from inside the pod network, not from the host's loopback.
#
# Defense in depth: in addition to Cloudflare Access gating entry at the
# edge (email-PIN policy below), origin_request.access on the ingress rule
# makes cloudflared itself validate the Cf-Access-Jwt-Assertion header
# before forwarding to Headlamp - a second, independent check.

resource "cloudflare_zero_trust_tunnel_cloudflared" "headlamp" {
  account_id = var.cloudflare_account_id
  name       = "${var.cluster_name}-headlamp"
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "headlamp" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.headlamp.id

  config = {
    ingress = [
      {
        hostname = var.cloudflare_tunnel_hostname
        service  = "http://headlamp.kube-system.svc.cluster.local:80"
        origin_request = {
          access = {
            required  = true
            team_name = var.cloudflare_team_name
            aud_tag   = [cloudflare_zero_trust_access_application.headlamp.aud]
          }
        }
      },
      {
        service = "http_status:404"
      }
    ]
  }
}

# cloudflared in the cluster authenticates and pulls the ingress config
# above using this token - delivered to the node as an Ansible host_var,
# then into a Kubernetes Secret by the headlamp_cloudflare_tunnel role.
data "cloudflare_zero_trust_tunnel_cloudflared_token" "headlamp" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.headlamp.id
}

# Written to its own file under ansible/host_vars/<hostname>/ (a
# directory - Ansible merges every file in it), not the same file as
# modules/cloudflare-tunnel's token, so the two modules never fight over
# ownership of one file.
resource "local_file" "cloudflare_headlamp_tunnel_host_vars" {
  filename        = var.ansible_host_vars_path
  file_permission = "0600"

  content = yamlencode({
    cloudflare_headlamp_tunnel_token = data.cloudflare_zero_trust_tunnel_cloudflared_token.headlamp.token
  })
}

resource "cloudflare_dns_record" "headlamp_tunnel" {
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_tunnel_hostname
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.headlamp.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}

# Allow policy: exact approved emails only. Do not use Everyone, an email
# domain, or a Bypass policy for this admin UI (Headlamp's service account
# has cluster-admin - see CLUSTER_BASE_ZERO_TRUST_GUIDE.md).
resource "cloudflare_zero_trust_access_policy" "headlamp_allow" {
  account_id = var.cloudflare_account_id
  name       = "${var.cluster_name}-headlamp-allow"
  decision   = "allow"

  include = [
    for email in var.cloudflare_access_allowed_emails : {
      email = {
        email = email
      }
    }
  ]
}

resource "cloudflare_zero_trust_access_application" "headlamp" {
  zone_id = var.cloudflare_zone_id
  domain  = var.cloudflare_tunnel_hostname
  name    = "${var.cluster_name}-headlamp"
  type    = "self_hosted"

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.headlamp_allow.id
      precedence = 1
    }
  ]
}
