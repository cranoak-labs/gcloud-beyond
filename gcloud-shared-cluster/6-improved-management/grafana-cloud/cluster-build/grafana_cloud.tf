# Grafana Cloud account-level resources. The stack itself already exists
# (created via the Grafana Cloud "Monitor Kubernetes" onboarding flow -
# see ../grafana-cloud.md for the origin screenshot); Terraform only
# looks it up and issues it a narrowly-scoped push credential. It never
# creates the stack and never touches anything inside the Kubernetes
# cluster - that's Ansible's job (see ../README.md).
data "grafana_cloud_organization" "current" {
  slug = var.grafana_cloud_org_slug
}

data "grafana_cloud_stack" "this" {
  slug = var.grafana_cloud_stack_slug
}

# Scoped to this one stack, metrics/logs *write* only - the k8s-monitoring
# Alloy collector only ever pushes data, it never reads anything back.
resource "grafana_cloud_access_policy" "k8s_monitoring" {
  region       = var.grafana_cloud_region
  name         = "k8s-monitoring-${var.cluster_name}"
  display_name = "k8s-monitoring (${var.cluster_name})"

  scopes = ["metrics:write", "logs:write"]

  realm {
    type       = "stack"
    identifier = data.grafana_cloud_stack.this.id
  }
}

resource "grafana_cloud_access_policy_token" "k8s_monitoring" {
  region           = var.grafana_cloud_region
  access_policy_id = grafana_cloud_access_policy.k8s_monitoring.policy_id
  name             = "k8s-monitoring-${var.cluster_name}-token"
  display_name     = "k8s-monitoring (${var.cluster_name}) token"
}
