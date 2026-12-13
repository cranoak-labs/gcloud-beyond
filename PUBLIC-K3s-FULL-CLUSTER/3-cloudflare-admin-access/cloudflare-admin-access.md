# Cloudflare Admin Access - Operator Guide

How to (re)apply, run, and verify the `*-admin.cranoak.org` stack that
fronts ArgoCD, Grafana, and Headlamp through Cloudflare Access + a single
Cloudflare Tunnel + a Cilium Gateway - no cloud load balancer anywhere.
Design rationale/decisions live in
[cloudflare-architecture.md](./cloudflare-archtecture.md)
this file is the "just tell me the commands" runbook.

## Limits

So the key free-tier numbers are:

| Feature                                                        | Free Tier Limit |
| :------------------------------------------------------------- | :-------------- |
| Cloudflare Access users (email login, Google, Microsoft, etc.) | 50 users        |
| Cloudflare Tunnels per account                                 | 1,000 tunnels   |
| Active cloudflared replicas per tunnel                         | 25              |
| Routes per account                                             | 50,000          |

## Architecture (current, live)

```
Browser
  |
Cloudflare Access  (login gate, one shared policy, one app per hostname)
  |
Cloudflare Tunnel  (single tunnel, ingress rule: hostname "*.cranoak.org")
  |
*.cranoak.org  (wildcard CNAME, free-tier Universal SSL - explicit records
                for labs/www/web/tech.cranoak.org still resolve first)
  |
cloudflared (Deployment, cloudflare-tunnel namespace, in-cluster only)
  |
Cilium Gateway "admin-gateway" (Gateway API, NodePort Service, HTTP :80)
  |-- HTTPRoute argocd-route   -> argocd-server.argocd:80
  |-- HTTPRoute grafana-route  -> monitoring-grafana.monitoring:80
  `-- HTTPRoute headlamp-route -> headlamp.kube-system:80
```

## Current live status

```
$ tofu output
cloudflare_admin_hostnames = {
  argocd   = "argocd-admin.cranoak.org"
  grafana  = "grafana-admin.cranoak.org"
  headlamp = "headlamp-admin.cranoak.org"
}
cloudflare_admin_tunnel_id = "da0512ed-49d5-4e2d-80c8-c0713a3ad322"
cloudflare_zone_id         = "676d6e5578dde4f902ca0075966e6eed"
instance_name              = "k3s-vm"
public_ip                  = "34.139.22.52"  # changes on VM stop/start - see Troubleshooting
```

## One-time setup: credentials file

`~/.cloudflared/gcloud-tunnels.sh` must export (name matches the
`gcloud-tunnels` API token created in the Cloudflare dashboard):

```bash
export TF_VAR_cloudflare_api_token="<token value>"
export TF_VAR_cloudflare_access_allowed_emails='["davidbenna@cranoak.org","admin@cranoak.org"]'
```

The token needs these permissions (confirmed working - see the Token
Summary screenshot, `image-1.png`, in this directory):

- `Account > Cloudflare Tunnel > Edit`
- `Account > Cloudflare One Connector: cloudflared > Edit`
- `Account > Access: Apps and Policies > Edit`
- `Zone > DNS > Edit`, scoped to `cranoak.org`

!!! note
    The `ACCOUNT_ID`/`AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY` lines left
    over in that file from an earlier R2 experiment are unused by this
    stack - harmless, safe to ignore or delete.

!!! warning
    Do **not** add a `TF_VAR_cloudflare_access_allowed_emails` default to
    `variables_cf.tf` itself, and do not manage this token with a
    `cloudflare_api_token` Terraform resource - both would either weaken
    the token's scope unnecessarily or persist the token's plaintext value
    in `.tfstate`. Create/edit it in the dashboard only (see
    [cloudflare-architecture.md](./cloudflare-archtecture.md), "Why the
    tunnel needs remotely-managed config" section for the related
    tunnel-token rationale).

## Rollout order (fresh apply, or after any change)

1. **If the VM was stopped/started**, refresh its public IP first (owned
   by the other stack, not this one):
   ```bash
   cd ../3-cis-k3s-test-cluster
   source ./setenv-tofu.sh   # sets TF_VAR_my_ip from your current IP
   tofu apply
   ```
2. **Cloudflare side** (tunnel, wildcard DNS, Access policy/apps - no
   cluster changes):
   ```bash
   cd cloudflare-admin-access
   source ~/.cloudflared/gcloud-tunnels.sh
   tofu apply
   ```
3. **Cluster side** (Gateway API, Gateway, HTTPRoutes, cloudflared):
   ```bash
   ansible-playbook ansible/cloudflare-admin-access.yml
   ```
   This always rolls out `cilium-operator` and the `cilium` DaemonSet, even
   if nothing changed - a few seconds of CNI blip on this single-node
   cluster. To avoid that when you only touched HTTPRoutes or the tunnel:
   ```bash
   ansible-playbook ansible/cloudflare-admin-access.yml --tags httproutes,cloudflared-admin
   ```

## Verifying it works

=== "No-login sanity check"

    Hubble UI / Prometheus - proves SSH + cluster health, unrelated to the
    Gateway work:

    ```bash
    ssh -L 8080:10.43.61.219:80 rocky@$(tofu output -raw public_ip)   # Hubble UI
    ssh -L 9090:10.43.176.105:9090 rocky@$(tofu output -raw public_ip) # Prometheus
    # then open http://localhost:8080 or :9090 in a browser
    ```

    !!! note
        ClusterIPs can change if those Services are recreated - re-check
        with `kubectl -n kube-system get svc hubble-ui` / `kubectl -n
        monitoring get svc monitoring-kube-prometheus-prometheus` if the
        forward fails.

=== "Gateway routing (no Cloudflare)"

    Proves Cilium Gateway + HTTPRoutes independent of the tunnel:

    ```bash
    ssh rocky@$(tofu output -raw public_ip)
    export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
    GW_IP=$(sudo -E k3s kubectl -n kube-system get svc cilium-gateway-admin-gateway -o jsonpath='{.spec.clusterIP}')
    curl -H "Host: argocd-admin.cranoak.org" "http://$GW_IP:80/"   # expect 200
    curl -H "Host: grafana-admin.cranoak.org" "http://$GW_IP:80/"  # expect 302 to /login (normal)
    curl -H "Host: headlamp-admin.cranoak.org" "http://$GW_IP:80/" # expect 200
    ```

=== "Full end-to-end (public, with Access)"

    ```bash
    curl -s -D - -o /dev/null https://argocd-admin.cranoak.org/ | grep -i location
    # expect a redirect to https://<team>.cloudflareaccess.com/cdn-cgi/access/login/...
    ```

    Then visit `https://argocd-admin.cranoak.org` (or grafana-admin/
    headlamp-admin) in a browser and log in with one of the allowed emails
    (one-time passcode via email, no password).

## VM stop/start behavior

Stopping and starting the control-plane VM is safe - the admin-access
stack is specifically designed around this.

=== "Survives automatically"

    No action needed:

    - The entire Cloudflare Tunnel/Access/DNS setup. `cloudflared` makes an
      *outbound-only* connection to Cloudflare's edge - it never depends on
      the VM's public IP. The wildcard DNS record points at
      `<tunnel-id>.cfargotunnel.com` (a Cloudflare-managed endpoint), not the
      VM's IP.
    - `k3s` itself - `systemctl is-enabled k3s` is `enabled`, so it starts on
      boot automatically.
    - Every pod (`cloudflared`, Cilium, ArgoCD, Grafana, Headlamp, the
      Gateway) - kubelet reconciles everything from etcd on the persistent
      disk once k3s is back up. No need to re-run Ansible.
    - `cloudflared`'s tunnel reconnection - automatic, using the same token
      already in its Secret.
    - The internal/private IP (`10.10.0.4`) - empirically confirmed stable
      across stop/start for this VM (GCE internal IPs aren't ephemeral the
      way external ones are).

=== "Breaks - needs a manual step"

    Only *your own* access to the VM, not the public admin-access stack:

    - The VM's **public** IP changes on every stop/start (GCE ephemeral IP).
      This only affects SSH/Ansible access to the box.
        - Fix: `cd ../3-cis-k3s-test-cluster && tofu apply` once (that stack
          owns the VM resource directly, so only its own apply refreshes
          `inventory.ini`). This directory's own `main_cf.tf` does a *live*
          lookup (`data "google_compute_instance"`), so it self-refreshes on
          its next `tofu plan`/`apply` - no manual step needed here.
        - If your own operator IP also changed, source `setenv-tofu.sh`
          first, or the SSH/API firewall rule gets destroyed (see
          Troubleshooting).

!!! success "Bottom line"
    `https://argocd-admin.cranoak.org` etc. come back on their own within a
    minute or two of the VM finishing boot (time for k3s + pods + the
    tunnel to reconnect).

## How to add/remove an allowed email

1. Edit `~/.cloudflared/gcloud-tunnels.sh`, updating the
   `TF_VAR_cloudflare_access_allowed_emails` JSON array:
   ```bash
   export TF_VAR_cloudflare_access_allowed_emails='["davidbenna@cranoak.org","admin@cranoak.org","danprovan@gmail.com"]'
   ```
2. Re-apply:
   ```bash
   cd cloudflare-admin-access
   source ~/.cloudflared/gcloud-tunnels.sh
   tofu apply
   ```
   This updates the one shared `cloudflare_zero_trust_access_policy` - all
   three Access applications (argocd/grafana/headlamp-admin) pick up the
   change immediately, no Ansible run needed.
3. The new person logs in at `https://<hostname>-admin.cranoak.org` with
   a one-time code emailed to them - no password, no Cloudflare account
   needed on their end.

!!! info "Limit"
    Cloudflare Access on the Free plan allows **50 users** (unique emails
    that have authenticated). Well above what this allow-list needs, but
    worth knowing before adding many more. (Cloudflare Tunnels: 1,000 per
    account; 25 active `cloudflared` replicas per tunnel; 50,000 routes
    per account - none of these are remotely close to being a constraint
    here.)

## Troubleshooting (things that bit us building this)

??? bug "403 Forbidden on tunnel/DNS/Access `tofu apply`"
    The API token lacks an Account-level permission (see "One-time setup"
    above). Edit the token in the dashboard - editing an existing token's
    permissions keeps the same secret value, no re-export needed.

??? bug "Wrong credentials file sourced"
    Make sure you're sourcing the right credentials file. It's
    `~/.cloudflared/gcloud-tunnels.sh`, not an older/different file that
    might still exist from earlier experiments.

??? bug "`cloudflare_dns_record` comment > 100 chars"
    Cloudflare rejects it with a 400. Keep DNS record comments short.

??? bug "Cilium Gateway stuck `Programmed: Unknown`/`AddressNotAssigned`"
    Cilium's default Gateway Service type is `LoadBalancer`, which never
    gets an address without a cloud-controller-manager (we don't want one
    - see goal #3 in `cloudflare-architecture.md`). Fixed via a dedicated
    `GatewayClass` + `CiliumGatewayClassConfig` forcing `NodePort` (see
    `ansible/roles/cilium_gateway_api/templates/gateway.yml.j2`).
    `Gateway.spec.infrastructure.parametersRef` does **not** work on this
    Cilium version - must go through `GatewayClass.spec.parametersRef`.

??? bug "`cilium-operator`/agent don't pick up new Helm flags"
    This chart's pod templates have no checksum/config annotation to
    auto-restart on a `cilium-config` ConfigMap change. The role
    explicitly runs `kubectl rollout restart deployment/cilium-operator`
    and `... daemonset/cilium` after every Helm upgrade - this matches
    Cilium's own documented upgrade instructions.

??? bug "Ansible `command:` silently mangles quotes/lists"
    The free-form string form always shlex-splits (strips quotes anywhere
    in the string, not just at token edges) and always stringifies
    templated lists. Use `command: argv: [...]` whenever an argument
    needs literal quotes/escapes (e.g. a jsonpath filter) or a
    Jinja-built list of arguments.

??? bug "ArgoCD redirecting `http://` to `https://` (infinite-loop risk behind a plain-HTTP tunnel)"
    `--set configs.params.server.insecure=true` silently builds a nested
    `{server: {insecure: true}}` structure instead of the chart's real
    flat ConfigMap key `server.insecure` - Helm's `--set` treats
    unescaped dots as nesting. Fixed in
    `3-cis-k3s-test-cluster/ansible/roles/argocd_install` with an escaped
    dot (`server\.insecure`).

??? bug "Public IP goes stale after a VM stop/start"
    `3-cis-k3s-test-cluster` owns the VM resource directly, so its
    `inventory.ini`/outputs only refresh on its own `tofu apply` (step 1
    above). This directory's `main_cf.tf` does a live
    `data "google_compute_instance"` lookup, so it refreshes
    automatically on its own next `tofu plan`/`apply` - no manual step
    needed here.

??? danger "Never run `tofu apply` in `3-cis-k3s-test-cluster` without sourcing `setenv-tofu.sh` first"
    Without `TF_VAR_my_ip`, the SSH/API firewall rule's `count` evaluates
    to 0 and gets destroyed, locking out SSH.

## Known follow-ups (not yet done)

- [ ] Grafana's `root_url` isn't set to `https://grafana-admin.cranoak.org`
      - cosmetic only (affects links Grafana generates internally, e.g.
      in alert notifications), not reachability.

!!! note "Current Access allow-list"
    `davidbenna@cranoak.org`, `admin@cranoak.org`, `danprovan@gmail.com` -
    see "How to add/remove an allowed email" above to change it.


## WEB Access

- [https://headlamp-admin.cranoak.org/](https://headlamp-admin.cranoak.org/)
- [https://argocd-admin.cranoak.org/](https://argocd-admin.cranoak.org/)
- [https://grafana-admin.cranoak.org/](https://grafana-admin.cranoak.org/)