# Cloudflare Tunnel + wildcard DNS + Access for the cluster's admin UIs
# (ArgoCD, Grafana, Headlamp), per 4-cloudflare-implementation-guide.md.
#
# Free-tier design: one single-level wildcard DNS record (*.cranoak.org,
# covered by Cloudflare's free Universal SSL) instead of a paid second-level
# wildcard (*.admin.cranoak.org, which needs Advanced Certificate Manager).
# Explicit records (labs/www/web/tech.cranoak.org) always resolve before a
# wildcard, so they're unaffected by this record.
#
# Each app still gets its own exact-hostname Access Application (not one
# app with a partial wildcard like "*-admin.cranoak.org") because Cloudflare
# Access domain matching is undocumented/unverified for partial-label
# wildcards - exact hostnames guarantee no accidental exposure of
# labs/www/web/tech. All three share one Access Policy, so the allow-list
# is still maintained in exactly one place.

locals {
  # Single Cilium Gateway (Gateway API) all three HTTPRoutes attach to -
  # created by Ansible, not Terraform (see 4-cloudflare-implementation-guide.md).
  gateway_name      = "admin-gateway"
  gateway_namespace = "kube-system"

  # Known admin UIs already running in the k3s-test-cluster (see
  # argocd_install/monitoring_install/headlamp_install roles there).
  # Kept as a local, not a variable: this list is specific to apps already
  # deployed in that cluster, not meant to vary per `tofu apply`. Extend it
  # here (and the matching Ansible HTTPRoute list) when a new admin tool is
  # added.
  admin_apps = {
    argocd = {
      hostname     = "argocd-admin.${var.cloudflare_domain}"
      service_name = "argocd-server"
      namespace    = "argocd"
      port         = 80
    }
    grafana = {
      hostname     = "grafana-admin.${var.cloudflare_domain}"
      service_name = "monitoring-grafana"
      namespace    = "monitoring"
      port         = 80
    }
    headlamp = {
      hostname     = "headlamp-admin.${var.cloudflare_domain}"
      service_name = "headlamp"
      namespace    = "kube-system"
      port         = 80
    }
  }
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "admin" {
  account_id = local.cloudflare_account_id
  name       = "${var.cluster_name}-admin"
  config_src = "cloudflare"
}

# Single ingress rule: every *.cranoak.org request cloudflared receives goes
# to the Cilium Gateway Service; the Gateway's own HTTPRoutes do the
# per-hostname fan-out to argocd/grafana/headlamp (see
# 4-cloudflare-implementation-guide.md "Updated architecture").
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "admin" {
  account_id = local.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.admin.id

  config = {
    ingress = [
      {
        hostname = "*.${var.cloudflare_domain}"
        service  = "http://cilium-gateway-${local.gateway_name}.${local.gateway_namespace}.svc.cluster.local:80"
      },
      {
        service = "http_status:404"
      }
    ]
  }
}

# cloudflared in the cluster authenticates and pulls the ingress config
# above using this token - no config.yml or credentials file needed on disk.
data "cloudflare_zero_trust_tunnel_cloudflared_token" "admin" {
  account_id = local.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.admin.id
}

# Written to its own host_vars file (not committed - see .gitignore) so the
# Ansible cloudflared_admin_tunnel role can pick up the token without it
# ever living in group_vars or inventory.ini.
resource "local_file" "cloudflare_admin_tunnel_host_vars" {
  filename        = "${path.module}/ansible/host_vars/${data.google_compute_instance.control_plane.name}/cloudflare-admin-tunnel.yml"
  file_permission = "0600"

  content = yamlencode({
    cloudflare_admin_tunnel_token = data.cloudflare_zero_trust_tunnel_cloudflared_token.admin.token
  })
}

# Non-secret companion file in the same host_vars directory (Ansible merges
# every file under host_vars/<hostname>/) - keeps the Gateway/HTTPRoute
# config Ansible needs in sync with local.admin_apps above, with Terraform
# as the single source of truth instead of hand-duplicating the app list.
resource "local_file" "cloudflare_admin_apps_host_vars" {
  filename = "${path.module}/ansible/host_vars/${data.google_compute_instance.control_plane.name}/cloudflare-admin-apps.yml"

  content = yamlencode({
    cloudflare_admin_wildcard_hostname = "*.${var.cloudflare_domain}"
    cloudflare_admin_gateway_name      = local.gateway_name
    cloudflare_admin_gateway_namespace = local.gateway_namespace
    cloudflare_admin_apps              = local.admin_apps
  })
}

resource "cloudflare_dns_record" "wildcard_admin" {
  zone_id = local.cloudflare_zone_id
  name    = "*.${var.cloudflare_domain}"
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.admin.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
  comment = "Wildcard -> Cloudflare Tunnel for cluster admin UIs (argocd/grafana/headlamp-admin)."
}

resource "cloudflare_zero_trust_access_policy" "admin_allow" {
  account_id = local.cloudflare_account_id
  name       = "${var.cluster_name}-admin-allow"
  decision   = "allow"

  include = [
    for email in var.cloudflare_access_allowed_emails : {
      email = {
        email = email
      }
    }
  ]
}

resource "cloudflare_zero_trust_access_application" "admin" {
  for_each = local.admin_apps

  zone_id = local.cloudflare_zone_id
  domain  = each.value.hostname
  name    = "${var.cluster_name}-${each.key}-admin"
  type    = "self_hosted"

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.admin_allow.id
      precedence = 1
    }
  ]
}
