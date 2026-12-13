# 🔗 Cloudflare Proxies (kubectl Tunnel)

Second tofu state for this build. Provisions a Cloudflare Tunnel for remote
`kubectl` access to the k3s API server. Does **not** publish Headlamp or any
other web UI — that is a separate, later build.

## Components

- `backend.tf` — remote state in Cloudflare R2 (S3-compatible API).
- `cloudflare.tf` — Terraform/OpenTofu owns the account-level Cloudflare
  objects: the Tunnel, its remotely-managed TCP ingress to
  `127.0.0.1:6443`, the `k3s.cranoaklabs.org` DNS route, and the Access
  application/policy that gates who can use it. It also renders
  `inventory.ini` for Ansible.
- `ansible/cloudflare-tunnel.yml` (role: `cloudflared_tunnel`) installs
  `cloudflared` on the control-plane node and registers it as a systemd
  service using the tunnel token Terraform produced.

## Depends on

- [k3s-cluster-headlamp](../k3s-cluster-headlamp/README.md) — this state
  reads that state's `control_plane_public_ips`/`control_plane_hostnames`
  outputs via `terraform_remote_state` (see `data_cf.tf`), reading its
  state directly out of OCI Object Storage. Apply that state first (and
  re-apply/refresh it if its outputs are stale/empty).
- An existing Cloudflare zone for `cranoaklabs.org` (already configured).
- **R2 activated** on your Cloudflare account (Dashboard → R2 → Enable R2;
  free tier is fine). Until activated, requests to
  `<account_id>.r2.cloudflarestorage.com` can fail at the connection/TLS
  level in ways indistinguishable from a network/firewall problem.

## Build

1. `source setenv.sh` — this state's own remote state lives in Cloudflare
   R2 (`AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY` from your R2 API token),
   and it also needs OCI Customer Secret Key creds
   (`TF_VAR_oci_s3_access_key`/`TF_VAR_oci_s3_secret_key`) purely to read
   the k3s-cluster-headlamp state out of OCI. See `setenv.sh` for exactly
   where each value comes from — nothing is stored in this repo.
2. First time only: run `./create_tofu_state.sh` to create the R2 bucket
   (must be run from a machine that can reach `*.r2.cloudflarestorage.com`
   — some restricted/sandboxed dev environments block that even when
   general Cloudflare API access works).
3. Copy `terraform.tfvars.example` to `terraform.tfvars` and fill in the
   `cloudflare_*` values (see comments for the required API token scopes).
4. `tofu init && tofu apply`
5. `ansible-playbook -i inventory.ini ansible/cloudflare-tunnel.yml`

## Using the tunnel for kubectl (day 2)

This is unattended/automated on the server side (steps above); these are
the one-time + per-session steps on your **workstation**.

**One-time setup:**

1. Install `cloudflared` locally:
   ```bash
   sudo mkdir -p --mode=0755 /usr/share/keyrings
   curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | \
     sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
   echo 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' | \
     sudo tee /etc/apt/sources.list.d/cloudflared.list
   sudo apt-get update && sudo apt-get install -y cloudflared
   ```
2. Copy the k3s kubeconfig from the control-plane node (see
   [CLUSTER_ADMIN_GUIDE.md Step 4](../k3s-cluster-headlamp/CLUSTER_ADMIN_GUIDE.md#step-4-access-hubble-and-establish-ssh-tunnel)
   if you haven't already): `~/.kube/oci-k3s-config`.
3. Add a second cluster+context to that kubeconfig, copying the existing
   `oci-ssh` cluster/context entries and changing only the copy's name and
   `server`:
   - Cluster name: `oci-cloudflare`, `server: https://127.0.0.1:6446`
   - Keep the same `certificate-authority-data` and
     `tls-server-name: controlplane-01`
   - Context name: `oci-cloudflare`, pointing at the new cluster, reusing
     the existing `user` entry

**Every session:**

```bash
# Terminal 1 - leave running in the foreground
cloudflared access login https://k3s.cranoaklabs.org   # only if not already authenticated
cloudflared access tcp --hostname k3s.cranoaklabs.org --url 127.0.0.1:6446

# Terminal 2
export KUBECONFIG=~/.kube/oci-k3s-config
kubectl config use-context oci-cloudflare
kubectl get nodes -o wide
```

Access only succeeds for the email(s) in `cloudflare_access_allowed_emails`
(`terraform.tfvars`). Unlike the SSH-tunnel method, this works from any
network and keeps working even if the control-plane's public IP changes
(e.g. after a stop/start cycle) — `cloudflared` on the node connects
*outbound* to Cloudflare's edge, so it doesn't depend on a stable public IP
at all.

See [CLUSTER_ADMIN_GUIDE.md](../k3s-cluster-headlamp/CLUSTER_ADMIN_GUIDE.md)
in the k3s-cluster-headlamp state for the admin token permissions table.

## Stopping and restarting the control-plane node

Safe to shut down overnight/when not in use and restart later — no
teardown needed. From `k3s-cluster-headlamp` (after `source setenv.sh`):

## CHANGE OUTPUT TO:

```txt
output "control_plane_instance_id" {
  value = oci_core_instance.control_plane.id
}

INSTANCE_ID=$(tofu output -raw control_plane_instance_id)
```

```bash
INSTANCE_ID=$(tofu state show oci_core_instance.control_plane | sed -n 's/^[[:space:]]*id[[:space:]]*=[[:space:]]*"\{0,1\}\(ocid1\.instance\.[^"]*\)"\{0,1\}$/\1/p')

# when done for the day - graceful shutdown
oci compute instance action --instance-id "$INSTANCE_ID" --action SOFTSTOP --wait-for-state STOPPED

# next time - bring it back up
oci compute instance action --instance-id "$INSTANCE_ID" --action START --wait-for-state RUNNING
```

- **Public IP is preserved across stop/start** on OCI (ephemeral public IPs
  only change on instance *termination*, not a stop) — existing SSH access,
  `inventory.ini`, and kubeconfig entries all keep working unchanged.
- **k3s and cloudflared both auto-start** on boot (`enabled: true` systemd
  units) — no manual restart of either needed.
- **The Cloudflare Tunnel is unaffected either way** — `cloudflared` on the
  node connects *outbound* to Cloudflare's edge, so `cloudflared access tcp
  --hostname k3s.cranoaklabs.org ...` keeps working regardless of the
  node's public IP.

## Troubleshooting: "already exists" on `tofu apply`

If `cloudflare_dns_record.k3s_api_tunnel` or
`cloudflare_zero_trust_access_application.k3s_api` fail with `400`/`409`
"already exists" errors, it means a DNS record or Access Application for
`k3s.cranoaklabs.org` already exists in Cloudflare outside this state —
most likely left over from an earlier manual `cloudflared tunnel create`
setup, or from re-running this state against a zone that already has one.

Find the existing resource IDs (read-only), then import them so Terraform
adopts and updates them in place instead of fighting over the name:

```bash
# DNS record ID: GET /zones/<zone_id>/dns_records?name=k3s.cranoaklabs.org
# Access app ID: GET /zones/<zone_id>/access/apps
curl -s "https://api.cloudflare.com/client/v4/zones/<zone_id>/dns_records?name=k3s.cranoaklabs.org" \
  -H "Authorization: Bearer $TF_VAR_cloudflare_api_token" | jq '.result[].id'
curl -s "https://api.cloudflare.com/client/v4/zones/<zone_id>/access/apps" \
  -H "Authorization: Bearer $TF_VAR_cloudflare_api_token" | jq '.result[] | select(.domain=="k3s.cranoaklabs.org") | .id'

tofu import cloudflare_dns_record.k3s_api_tunnel <zone_id>/<dns_record_id>
tofu import cloudflare_zero_trust_access_application.k3s_api zones/<zone_id>/<app_id>

tofu plan -out tfplan   # review the diff, then:
tofu apply tfplan
```

The resulting plan should show the DNS record's `content` updating to this
state's tunnel (`cloudflare_zero_trust_tunnel_cloudflared.k3s_api.id` +
`.cfargotunnel.com`) and the Access Application's `policies` consolidating
onto the Terraform-managed `cloudflare_zero_trust_access_policy.k3s_api_allow`
— both in-place updates, nothing destroyed.

## Future work

[CLOUDFLARE_REFACTOR.md](./CLOUDFLARE_REFACTOR.md) is a design proposal for
publishing Headlamp (and other web UIs) through Cloudflare Access. It is not
implemented yet.
