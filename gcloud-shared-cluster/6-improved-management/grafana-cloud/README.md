# Grafana Cloud Monitoring - Operator Guide

Replaces the in-cluster Prometheus/Grafana with Grafana Cloud's hosted
metrics and logs, using the `grafana/k8s-monitoring` Helm chart (an
Alloy-based collector). See [grafana-cloud.md](./grafana-cloud.md) for the
original goal statement and the "Monitor Kubernetes" onboarding screenshot
this stage follows.

## Architecture

Same split as the rest of this repo (see
[cloudflare-archtecture.md](../../3-cloudflare-admin-access/cloudflare-archtecture.md)):
Terraform owns account-level resources only, Ansible owns everything
inside the cluster.

- **Terraform** (`cluster-build/grafana_cloud.tf`) looks up the existing
  Grafana Cloud stack (created via the onboarding flow, not by Terraform)
  and issues it a narrowly-scoped push-only credential (`metrics:write`,
  `logs:write`, nothing else) via `grafana_cloud_access_policy` +
  `grafana_cloud_access_policy_token`. It never calls the Kubernetes API.
- **Ansible** (`cluster-build/ansible/roles/grafana_cloud_install`)
  installs the `k8s-monitoring` Helm chart in-cluster with that
  credential, the same direct-Helm pattern
  `2-cis-k3s-test-cluster`'s `monitoring_install` role already uses for
  the stack this replaces.

!!! note "Bootstrap chicken-and-egg: the Grafana Cloud Access Policy Token"
    Terraform's `grafana` provider can't create its own first credential -
    something has to already have permission to call the Grafana Cloud API
    before Terraform can manage anything there. Create this one by hand in
    the Grafana Cloud UI (**Administration > Users and access > Access
    Policies**), scoped to `accesspolicies:read`/`write`/`delete` on the
    `org` realm, then export it as `TF_VAR_grafana_cloud_access_policy_token`
    - same bootstrap pattern `3-cloudflare-admin-access` uses for the
    Cloudflare API token (never a `_token` Terraform resource for the
    bootstrap credential itself).

!!! note "State backend: the existing shared GCS bucket"
    Despite managing a Grafana Cloud resource, this stage's own Terraform
    *state* stays in `cranoak-org-tofu-state` (prefix
    `0-shared-platform-project/grafana-cloud`) - the same bucket every
    other stage uses. There's no chicken-and-egg problem there since that
    bucket and its credentials already exist; only the Grafana Cloud API
    credential itself needs the manual bootstrap step above.

## Prerequisites

1. A Grafana Cloud stack already exists (the "Monitor Kubernetes"
   onboarding flow - see [grafana-cloud.md](./grafana-cloud.md)).
2. Remove any existing in-cluster Prometheus/Grafana yourself first -
   not scripted here, since whether it's `monitoring_install`'s direct
   Helm release or `argocd_prometheus_app`'s GitOps Application (or
   neither) depends on what's actually live on the cluster right now.
3. The control-plane VM is `RUNNING` (same precondition every other
   stage's `tofu apply` enforces).

## Rollout order

1. **Bootstrap the Access Policy Token** (one-time, manual - see note
   above), then add it to `~/.cloudflared/gcloud-tunnels.sh` alongside
   the other `TF_VAR_*` secrets:
   ```bash
   export TF_VAR_grafana_cloud_access_policy_token="<paste the generated value here>"
   ```
2. **Set the plain (non-secret) account details**, from your Grafana
   Cloud account (Administration > General for the org slug; the stack's
   own settings page for its slug; the Access Policies page's region
   selector for the region):
   ```bash
   export TF_VAR_grafana_cloud_org_slug="<your org slug>"
   export TF_VAR_grafana_cloud_stack_slug="<your stack slug>"
   export TF_VAR_grafana_cloud_region="<e.g. prod-us-east-0>"
   ```
3. **Apply the Terraform stage**:
   ```bash
   cd cluster-build
   source ./setenv-tofu.sh
   tofu init
   tofu apply
   ```
4. **Copy the plain outputs into
   `ansible/group_vars/kube_cluster/vars.yml`**, replacing the
   `REPLACE_WITH_tofu_output_*` placeholders:
   ```bash
   tofu output -raw grafana_cloud_prometheus_remote_write_endpoint
   tofu output -raw grafana_cloud_prometheus_username
   tofu output -raw grafana_cloud_logs_url
   tofu output -raw grafana_cloud_logs_username
   ```
5. **Store the push token in `vault.yml`** (never in `vars.yml` - it's
   the one secret in this stage):
   ```bash
   cd ansible/group_vars/kube_cluster
   cp vault.yml.example vault.yml   # first time only
   ansible-vault edit vault.yml --vault-password-file ~/.config/cranoaklabs/k3s-rancher-vault-pass
   # set vault_grafana_cloud_token to:
   tofu output -raw grafana_cloud_access_policy_token
   ```
6. **Run the playbook**:
   ```bash
   cd cluster-build
   ansible-playbook -i inventory.ini ansible/grafana-cloud-install.yml
   ```

## Verifying it works

```bash
sudo /usr/local/bin/k3s kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml \
  -n monitoring get pods
```

Then check the Grafana Cloud UI: **your stack > Infrastructure >
Kubernetes** should show the cluster (`grafana_cloud_cluster_name` from
`vars.yml`) and start populating metrics/logs within a few minutes.

## Troubleshooting

??? bug "`helm repo add` or `helm install` can't find the chart"
    An earlier scratch version of this doc had the Helm repository URL
    wrong (`https://github.io`, not a real chart repo). The correct one
    is `https://grafana.github.io/helm-charts`, which is what
    `grafana_cloud_install`'s tasks already use - if you're troubleshooting
    a hand-run command instead of the role, double-check you copied the
    right URL.

??? bug "Data isn't showing up in Grafana Cloud (401/403 in the Alloy pod logs)"
    Check `kubectl -n monitoring logs -l app.kubernetes.io/name=alloy` for
    an auth error, then confirm the access policy's `scopes` include both
    `metrics:write` and `logs:write` and its `realm` matches the stack you
    pointed `grafana_cloud_stack_slug` at - a token scoped to the wrong
    stack authenticates fine but silently drops everything it's sent.

## Known follow-ups (not yet done)

- [ ] Not yet applied against the live cluster - `tofu apply` and the
      Ansible playbook above are validated (`tofu validate`,
      `ansible-playbook --syntax-check`, and a standalone render of the
      Helm values template) but not yet run for real.
- [ ] No dashboards or alerting rules are provisioned by this stage -
      Grafana Cloud ships default Kubernetes dashboards with the
      `k8s-monitoring` integration, but anything custom is still manual.
