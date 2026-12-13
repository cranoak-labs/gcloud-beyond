# Cluster Base + Zero Trust Guide

Single-node k3s control plane on OCI, built with OpenTofu, bootstrapped
with Ansible, networked with Cilium — and accessed through a zero-trust
layer (OCI Bastion Managed SSH, no inbound jump server) instead of a
plain public-IP SSH exposure. This is the one guide for the whole stack:
infrastructure, cluster bootstrap, Bastion access, and the Headlamp UI.

## Index

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Important Constraints](#important-constraints)
- [Architecture](#architecture)
- [Build Everything (OpenTofu)](#build-everything-opentofu)
- [SSH Access to the Control Plane](#ssh-access-to-the-control-plane)
- [Cloudflare SSH/API Tunnel](#cloudflare-sshapi-tunnel-alternative-access-path)
- [Post-Install Start/Stop Quickstart](#post-install-startstop-quickstart)
- [Bootstrap the Cluster with Ansible](#bootstrap-the-cluster-with-ansible)
- [Validate the Base Cluster](#validate-the-base-cluster)
- [Access the Kubernetes API and Hubble](#access-the-kubernetes-api-and-hubble)
- [Install Headlamp](#install-headlamp)
- [Cloudflare Headlamp Proxy](#cloudflare-headlamp-proxy-alternative-access-path)
- [Appendix: Bastion Cost and Architecture Notes](#appendix-bastion-cost-and-architecture-notes)
- [Troubleshooting](#troubleshooting)

## Overview

This repo provisions, in one `tofu apply`:

1. a shared OCI network (VCN, public subnet, Internet Gateway, route
   table, and an OCI Bastion) — `modules/oci-shared-network`
2. a single k3s control-plane instance on that network — `modules/k3s-cluster-headlamp`

Then, separately:

3. bootstraps k3s, Cilium, and Hubble with Ansible
4. validates cluster health
5. installs Headlamp over a tunnel, with the tunnel's only path to the
   cluster being an OCI Bastion Managed SSH session — not a public IP

Wireguard + Cloudflare Tunnel remain the primary zero-trust access path
for the broader platform this demo sits inside; the Bastion here is
specifically for reaching the lab instances this repo provisions.

## Prerequisites

- OCI account with credentials in `~/.oci/config`
- OpenTofu installed
- Ansible installed
- local `jq`, `curl`, `ssh`, and `scp`
- SSH keypair that matches the paths configured in `terraform.tfvars`
- Remote state bucket + Customer Secret Key created once via
  `source setenv.sh && ./create_tofu_state.sh` (see "Build Everything"
  below, and `terraform.tfvars.example` for where each `backend.tf` value
  comes from)

## Important Constraints

- OCI Always Free tier is tight on capacity. Keep sizing conservative.
- This lab is designed around k3s because it is lighter than kubeadm for long-running OCI labs.
- The active cluster flow here is Ubuntu + k3s. Some older Markdown files in this repo are broader reference material or legacy notes and should not override the steps below.
- **Every `tofu` command in this guide runs from this directory (`PUBLIC_RELEASE/`)** — network and cluster build from a single combined root (`main.tf`, `backend.tf`); `modules/oci-shared-network` and `modules/k3s-cluster-headlamp` hold the actual resource definitions.
- **Every `ansible`/`ansible-playbook` command in this guide runs from `ansible/`** — that's where `inventory.ini` and the playbooks live.

## Architecture

```text
Laptop
   │
   │  (preferred)                (fallback)
   ▼                                 ▼
OCI Bastion Service          Public IP + security list
   │                                 │
   └──────────────┬──────────────────┘
                  ▼
        K3s Control Plane (private IP)
                  │
                  ▼
           kubectl / helm / Headlamp
```

The control-plane instance keeps its public IP (needed for outbound
package/image pulls — there's no NAT Gateway in this network, see the
Appendix for why), but the *preferred* path for interactive/administrative
access is the OCI Bastion, which reaches the instance's **private** IP
only. Direct SSH to the public IP is kept as a documented fallback, not
removed.

## Build Everything (OpenTofu)

One combined apply builds the whole stack — VCN, subnet, IGW, route
table, Bastion, *and* the k3s control-plane instance — in the correct
order, because `main.tf` passes `module.network`'s outputs (`vcn_id`,
`public_subnet_ids[0]`) directly into `module.cluster` as explicit inputs
(not a live tag-based rediscovery after the fact).

Remote state lives in OCI Object Storage (`backend.tf`), authenticated via
an OCI Customer Secret Key. One-time only, per machine/account (safe to
re-run — it skips anything that already exists):

```bash
source ./setenv.sh
./create_tofu_state.sh
```

This creates the `oci-cka-gitops-tfstate` bucket and a Customer Secret Key,
writing credentials to `~/.oci/oci-tfstate-s3-creds.sh` (outside this repo,
never committed). `setenv.sh` picks that file up automatically from then on
and exports `AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY` for the `s3` backend.
Skip straight to `tofu init` below if that file already exists.

```bash
source ./setenv.sh
tofu init
tofu plan -out tfplan
tofu apply tfplan
```

Check user data success:

```bash
export CONTROLPLANE_IP=$(tofu output -json control_plane_public_ips | jq -r '.[0]')
ssh ubuntu@$CONTROLPLANE_IP 'cloud-init status --wait --long'
ssh ubuntu@$CONTROLPLANE_IP 'which k3s && sudo systemctl is-active k3s'
ssh ubuntu@$CONTROLPLANE_IP 'python3 --version'
```

What this should leave behind:

- a VCN, subnet, IGW, route table, and Bastion (shared network)
- a control-plane VM
- `ansible/inventory.ini` rendered from `modules/k3s-cluster-headlamp/inventory.tpl`
- public IP available for SSH; Bastion Managed SSH is the preferred path
  for interactive/administrative access (see below) — Ansible commands
  also route through it by default once `bastion-connect.sh` has been sourced
- cloud-init launched from `user_data_ubuntu-k3s.tpl`

## SSH Access to the Control Plane

Two ways to reach the control-plane node. **OCI Bastion is the preferred
method**; direct SSH via the public IP remains available as a documented
fallback.

### What the Bastion service actually is

It's OCI's fully-managed equivalent of a jump host / proxy — conceptually
similar to AWS SSM Session Manager, but brokering plain SSH sessions
instead of SSM's own agent-based protocol:

- **No standing jump server to run or patch.** Unlike a traditional
  self-managed bastion (an instance you SSH into first, then hop from),
  OCI's Bastion is a control-plane service with no instance of your own
  to maintain — nothing to patch, size, or leave running.
- **It's a broker, not a relay of your traffic's contents.** You create a
  short-lived session (`oci bastion session create-managed-ssh`),
  supplying your own public key at creation time. The Bastion service
  temporarily authorizes that key on the target instance (via the Oracle
  Cloud Agent's "Bastion" plugin) and opens a scoped TCP tunnel to it.
  Your SSH client then tunnels straight through to the target's real
  sshd using standard Linux/OpenSSH — there's no special session agent
  or proprietary protocol on the target side, which is the main contrast
  with AWS SSM (SSM instead uses its own agent + IAM policy to broker a
  session, with no SSH/sshd involved at all on the target).
- **Access is time-boxed and revocable by design.** Sessions expire
  automatically (`--session-ttl`, max 3h), and the authorized key is only
  valid on the target for that session's lifetime — there's no long-lived
  key or standing network path left behind afterward.
- **It lets you reach instances without a public IP.** Session traffic
  targets the instance's *private* IP; the Bastion service itself sits in
  the VCN and is what's reachable from outside.

### Requirements

- The target instance's `oci_core_instance` resource must enable the
  Oracle Cloud Agent's **Bastion** plugin via an `agent_config` block
  (already done in `modules/k3s-cluster-headlamp/instance_k3s.tf`):

  ```hcl
  agent_config {
    is_monitoring_disabled = false
    is_management_disabled = false

    plugins_config {
      name          = "Bastion"
      desired_state = "ENABLED"
    }
  }
  ```

  Without this, Managed SSH session creation fails with:
  `To create a Managed SSH session, the Bastion plugin must be enabled on the target instance.`
- After applying, allow ~1–2 minutes for the in-instance agent to register
  the plugin with the Bastion service before creating a session.

### Option A: OCI Bastion Managed SSH tunnel (preferred)

A single shared helper creates the session and wires everything up —
`ansible_host`/`ansible_ssh_common_args` in `ansible/inventory.ini`, a
`CONTROLPLANE_IP` env var set to the private IP, and a ready-to-copy
manual `ssh` command — in one step:

```bash
source ./bastion-connect.sh
```

This looks up `bastion_id`, the instance OCID, and the private IP — all
from the single combined state (one `tofu apply` builds network + cluster
together) — creates a Managed SSH session (`--session-ttl`, default 30m,
max 3h), and patches `ansible/inventory.ini` so both
`ansible`/`ansible-playbook` and manual `ssh` route through it. Re-source
it whenever the session expires, **and every time after `tofu apply`
touches `module.cluster.local_file.ansible_inventory`** — a re-apply
regenerates `inventory.ini` from the template (private IP, no
`ProxyCommand`), since ephemeral session state can't be tracked in
OpenTofu state.

**Known reliability caveat**: Managed SSH sessions have a real TTL, and in
practice session-creation itself can occasionally take much longer than
expected (observed: a brand-new Bastion needing up to ~15–30 min before
session creation reliably succeeds, even though the Bastion plugin already
shows `RUNNING`). For a long multi-step process like a full Ansible
playbook run, this means a session can expire mid-run if there's a gap
between steps — in one observed case, large unpredictable gaps between
tool-call executions caused sessions to expire well before their 30-minute
TTL should have allowed. If you hit `Connection closed by UNKNOWN port
65535` partway through an Ansible run, it's very likely the session died
— either switch to Option B (direct SSH, no TTL) for that run, or
re-source `bastion-connect.sh` and re-run the (idempotent) playbook
immediately afterward, back to back, to minimize the gap.

Manual connect (also printed by the script):

```bash
ssh -i ~/.ssh/id_ed25519 \
  -o ProxyCommand="ssh -i ~/.ssh/id_ed25519 -W %h:%p -p 22 ${BASTION_SESSION_ID}@host.bastion.us-ashburn-1.oci.oraclecloud.com" \
  ubuntu@$CONTROLPLANE_IP
```

Sessions reach the control-plane's *private* IP only — no change to the
public IP or security list.

### Option B: Direct SSH via public IP (fallback)

```bash
source ./setenv.sh
export CONTROLPLANE_IP=$(tofu output -json control_plane_public_ips | jq -r '.[0]')
ssh ubuntu@$CONTROLPLANE_IP
```

Restricted to `var.my_ip` by `oci_core_default_security_list.restrict_ssh`
in `modules/k3s-cluster-headlamp/instance_k3s.tf`. Useful if a Bastion
session can't be created (for example, right after a fresh `tofu apply`,
before the agent has registered the plugin), for quick diagnostics, or for
any multi-step process (like a full Ansible bootstrap) where a Bastion
session's TTL risks expiring partway through.

### Getting the bastion_ocid (manual/scripted use)

In practice you won't run this by hand — `bastion-connect.sh` looks it up
automatically, along with the instance OCID and private IP:

```bash
source ./setenv.sh
tofu output -raw bastion_id
```

## Cloudflare SSH/API Tunnel (alternative access path)

A third way to reach the k3s API, independent of both the Bastion session
and direct public-IP SSH: `module.cloudflare_tunnel` (in `main.tf`)
provisions a Cloudflare Tunnel that proxies raw TCP to
`127.0.0.1:6443` on the control plane, fronted by a Cloudflare Access
application/policy (email allowlist). Unlike the Bastion path, this
doesn't depend on a stable public IP at all — `cloudflared` on the node
connects *outbound* to Cloudflare's edge, so it keeps working even across
a stop/start cycle that changes the node's IP.

This mirrors an already-tested implementation from
`PUBLIC_RELEASE_CKA_Zero_Trust/3-cloudflare-kubectl-proxy/cloudflare-proxies`,
adapted to this repo's single-root convention: `control_plane_hostname`
is passed in directly from `module.cluster`'s output instead of a
cross-state `terraform_remote_state` lookup.

Because the tunnel's ingress uses a `tcp://` service (raw TCP
passthrough), `cloudflared` never terminates TLS for Kubernetes API
traffic — kubectl still validates the k3s API server's own certificate
end-to-end, same as the direct-SSH and Bastion paths.

### One-time setup

Requires `cloudflare_api_token`/`cloudflare_account_id`/`cloudflare_zone_id`/
`cloudflare_tunnel_hostname`/`cloudflare_access_allowed_emails` (see
`terraform.tfvars.example`) and an existing Cloudflare zone. `setenv.sh`
loads `cloudflare_api_token` from `~/.cloudflared/dave-terraform-token.sh`
automatically — nothing Cloudflare-related is stored in this repo.

```bash
source ./setenv.sh
tofu apply tfplan   # provisions the tunnel, DNS record, and Access app/policy

ansible-playbook -i ansible/inventory.ini ansible/cloudflare-tunnel.yml
```

The Ansible run installs `cloudflared` on the control plane and registers
it as a systemd service using a tunnel token Terraform produced — the
token is written to `ansible/host_vars/<hostname>/cloudflare-api-tunnel.yml`
(gitignored, never committed; `host_vars/<hostname>/` is a directory so
Ansible merges every file in it, letting this tunnel and the Headlamp
tunnel below each own a separate file), not into `inventory.ini` itself,
keeping the cluster module decoupled from Cloudflare specifics.

Then, on your workstation (one-time):

```bash
./set-cloudflare-ssh-tunnel.sh        # defaults to local port 6446
```

This installs `cloudflared` locally if missing, and adds an
`oci-cloudflare` cluster+context to `~/.kube/oci-k3s-config` (cloning your
existing entry, changing only `server` to `https://127.0.0.1:6446`) —
**entirely outside this repo**; the script refuses to write a kubeconfig
path that resolves inside it, and a timestamped backup is made before any
edit. Kubeconfigs must never end up in version control.

### Every session

```bash
# Terminal 1 — leave running in the foreground
cloudflared access login https://k3s.cranoaklabs.org   # only if not already authenticated
cloudflared access tcp --hostname k3s.cranoaklabs.org --url 127.0.0.1:6446

# Terminal 2
export KUBECONFIG=~/.kube/oci-k3s-config
kubectl config use-context oci-cloudflare
kubectl get nodes -o wide
```

Access only succeeds for the email(s) in `cloudflare_access_allowed_emails`.

## Post-Install Start/Stop Quickstart

Shut down the k3s cluster when not using it, to avoid idle compute cost:

```bash
# set oci values (also exports AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY
# for the s3 backend from ~/.oci/oci-tfstate-s3-creds.sh, if present)
source ./setenv.sh

# Get instance id
INSTANCE_ID=$(tofu state show module.cluster.oci_core_instance.control_plane | sed -n 's/^[[:space:]]*id[[:space:]]*=[[:space:]]*"\{0,1\}\(ocid1\.instance\.[^"]*\)"\{0,1\}$/\1/p')
echo "$INSTANCE_ID"

# Get the primary VNIC OCID
VNIC_ID=$(oci compute instance list-vnics \
    --instance-id "$INSTANCE_ID" \
    --query "data[0].id" \
    --raw-output)
# Get the public IP address
CONTROLPLANE_IP=$(oci network vnic get \
    --vnic-id "$VNIC_ID" \
    --query "data.\"public-ip\"" \
    --raw-output)

echo "$CONTROLPLANE_IP"

# check that cloud_init installed python
ssh ubuntu@$CONTROLPLANE_IP 'python3 --version'

## Check Status
oci compute instance list --compartment-id "$TF_VAR_compartment_ocid" --query "data[].{name:\"display-name\", state:\"lifecycle-state\"}" --output table
oci compute instance get --instance-id "$INSTANCE_ID" --query 'data."lifecycle-state"' --raw-output

## Stop instance
oci compute instance action --instance-id "$INSTANCE_ID" --action SOFTSTOP --wait-for-state STOPPED

## START
oci compute instance action --instance-id "$INSTANCE_ID" --action START --wait-for-state RUNNING

# jq way
oci compute instance get --instance-id "$INSTANCE_ID" | jq -r '.data["lifecycle-state"]'

## Quick cluster checks over SSH
ssh ubuntu@$CONTROLPLANE_IP 'sudo /usr/local/bin/k3s kubectl get nodes -o wide'
ssh ubuntu@$CONTROLPLANE_IP 'sudo /usr/local/bin/k3s kubectl get pods -A'
ssh ubuntu@$CONTROLPLANE_IP 'sudo /usr/local/bin/k3s kubectl -n kube-system get endpoints hubble-ui hubble-relay'
ssh ubuntu@$CONTROLPLANE_IP 'systemctl is-active k3s'
ssh ubuntu@$CONTROLPLANE_IP 'systemctl status k3s-host-firewall.service --no-pager'
ssh ubuntu@$CONTROLPLANE_IP 'sudo iptables -S | egrep "10\.1\.20\.0/24|10\.42\.0\.0/16|10\.43\.0\.0/16|icmp-host-prohibited"'
```

## Bootstrap the Cluster with Ansible

The base cluster playbook is `cluster-bootstrap.yml`, run from `ansible/`:

```bash
cd ansible
test -f inventory.ini
ansible-inventory -i inventory.ini --list
ansible -i inventory.ini control_plane -m ping -T 5
```

If the node was rebuilt and SSH host keys changed:

```bash
ssh-keygen -R "$(awk -F'ansible_host=' '/ansible_host=/{split($2,a," "); print a[1]}' inventory.ini)"
```

It applies three roles in order:

1. `node_prep`
2. `k3s_server`
3. `cilium_install`

Run:

```bash
ansible-playbook -i inventory.ini cluster-bootstrap.yml --syntax-check
ansible-playbook -i inventory.ini cluster-bootstrap.yml
```

Useful variations:

```bash
ansible-playbook -i inventory.ini cluster-bootstrap.yml --limit control_plane
ansible-playbook -i inventory.ini cluster-bootstrap.yml --tags node_prep
ansible-playbook -i inventory.ini cluster-bootstrap.yml --tags k3s_server
ansible-playbook -i inventory.ini cluster-bootstrap.yml --tags cilium
```

Relevant defaults are in `ansible/group_vars/kube_cluster.yml`.

Current intent:

- k3s manages the single control-plane node
- `flannel` is disabled
- `kube-proxy` is disabled
- `servicelb` is disabled
- `traefik` is disabled
- Cilium owns service routing and CNI behavior

## Validate the Base Cluster

Run these from `ansible/`:

```bash
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl get nodes -o wide'
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl get pods -A'
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system get pods -o wide'
ansible -i inventory.ini control_plane -b -m shell -a 'systemctl status k3s --no-pager'
```

Healthy baseline:

- node shows `Ready`
- `cilium` pod is `Running`
- one `cilium-operator` may remain `Pending` on a single-node cluster
- `coredns`, `metrics-server`, `local-path-provisioner`, and `hubble-relay` should eventually become healthy

If you want to inspect directly on the node:

```bash
export CONTROLPLANE_IP=$(tofu output -json control_plane_public_ips | jq -r '.[0]')
ssh -i ~/.ssh/id_ed25519 ubuntu@$CONTROLPLANE_IP

sudo systemctl status k3s --no-pager
sudo journalctl -u k3s -n 120 --no-pager
sudo k3s kubectl get nodes -o wide
sudo k3s kubectl get pods -A
```

## Access the Kubernetes API and Hubble

Copy kubeconfig from the node (either access path reaches the same node;
using the public IP here is simplest for a one-time `scp`):

```bash
export CONTROLPLANE_IP=$(tofu output -json control_plane_public_ips | jq -r '.[0]')
rm -f ~/.kube/oci-k3s-config
scp ubuntu@${CONTROLPLANE_IP}:/home/ubuntu/.kube/config ~/.kube/oci-k3s-config
```

Edit the copied kubeconfig and change the cluster server to:

```yaml
server: https://127.0.0.1:6443
tls-server-name: controlplane-01
```

### Open the tunnel to the Kubernetes API (port 6443)

Use different consoles, or put the tunnel in the background with `&` — if
you don't background it, the foreground session just becomes an
interactive shell on the control-plane instance.

#### Option A: through the OCI Bastion session (preferred)

```bash
source ./bastion-connect.sh   # creates/refreshes the session, sets $BASTION_SESSION_ID

ssh -i ~/.ssh/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -o ProxyCommand="ssh -i ~/.ssh/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -W %h:%p -p 22 ${BASTION_SESSION_ID}@host.bastion.us-ashburn-1.oci.oraclecloud.com" \
  -L 6443:127.0.0.1:6443 -N ubuntu@$CONTROLPLANE_IP
```

`-N` backgrounds cleanly (no remote shell, just the forward) — this is the
flow validated end-to-end for Headlamp access below.

#### Option B: direct SSH via public IP (fallback)

```bash
export CONTROLPLANE_IP=$(tofu output -json control_plane_public_ips | jq -r '.[0]')
ssh -L 6443:127.0.0.1:6443 ubuntu@$CONTROLPLANE_IP
```

### Exporting KUBECONFIG and proxying the cluster

```bash
export KUBECONFIG=~/.kube/oci-k3s-config
kubectl get nodes -o wide
kubectl get pods -A

# start local kubectl proxy for cluster web UIs (background it with &)
kubectl proxy --port 8888 --kubeconfig ~/.kube/oci-k3s-config &

# To stop:
PID=$(ps -elf|grep "kubectl proxy"|grep -v "grep"|awk '{print $4}')
kill -9 $PID
```

`kubectl proxy` base URL: `http://127.0.0.1:8888`

- Hubble URL `http://127.0.0.1:8888/api/v1/namespaces/kube-system/services/hubble-ui:http/proxy/`

## Install Headlamp

Run these commands in the workstation/VS Code terminal, not the
`ubuntu@controlplane-01` SSH console. Keep the tunnel from the previous
section open: local port `6443` forwards to the control plane's
Kubernetes API. Helm and kubectl both use that tunnel through the copied
kubeconfig.

> Validated end-to-end through the OCI Bastion tunnel (Option A above):
> Helm install → `deployed`, `1/1 Running`, and
> `curl http://127.0.0.1:8081/` returned `HTTP 200` with the tunnel's only
> path to the API being the Bastion Managed SSH session.

```bash
export KUBECONFIG=~/.kube/oci-k3s-config
kubectl get nodes

helm repo add headlamp https://kubernetes-sigs.github.io/headlamp/
helm repo update headlamp

helm upgrade --install headlamp headlamp/headlamp \
  --version 0.46.0 \
  --namespace kube-system \
  --set service.type=ClusterIP \
  --set ingress.enabled=false \
  --wait --timeout 5m
```

Headlamp stays private: no public ingress, NodePort, or load balancer is
created. The chart creates the `headlamp` service account and binds it to
`cluster-admin`; its login token grants full cluster administration.

Quick validation:

```bash
helm -n kube-system status headlamp
kubectl -n kube-system rollout status deployment/headlamp --timeout=60s
kubectl -n kube-system get pods,svc,sa \
  -l app.kubernetes.io/name=headlamp
```

Expect Helm status `deployed`, one `1/1 Running` pod, and a `ClusterIP`
service on port `80`.

### Access Headlamp UI over the existing SSH tunnel

In another workstation/VS Code terminal, run this in the foreground and
leave it open (pick a local port that's free — the example below uses
`8081`):

```bash
kubectl --kubeconfig ~/.kube/oci-k3s-config -n kube-system \
  port-forward --address 127.0.0.1 svc/headlamp 8081:80
```

Open [http://127.0.0.1:8081](http://127.0.0.1:8081).
If VS Code is connected to a remote development host, use its **Ports**
panel to forward that port to your browser machine, keeping visibility
private. Here, localhost is the machine running `kubectl port-forward`.

Generate a short-lived login token in another terminal and paste it into
Headlamp's token login screen:

```bash
kubectl --kubeconfig ~/.kube/oci-k3s-config -n kube-system \
  create token headlamp --duration=1h

# 24 hour token
kubectl --kubeconfig ~/.kube/oci-k3s-config -n kube-system \
  create token headlamp --duration=24h
```

Treat the token as a password; do not commit or share it. Generate a new
token when it expires. No permanent service-account token Secret is needed.

Validate the UI from the machine running the port-forward:

```bash
curl --fail --silent --show-error -o /dev/null \
  -w 'Headlamp HTTP %{http_code}\n' http://127.0.0.1:8081/
```

Leave the `kubectl proxy --port 8888` from the previous section running
for Hubble or other UIs — Headlamp uses the dedicated port-forward above,
which does not require changing its base URL. Do not use the Kubernetes
service-proxy URL for Headlamp: serving it under that subpath requires a
matching `config.baseURL` and separate validation of its assets and API
routes.

Stop the Headlamp port-forward with `Ctrl+C`. After restarting the SSH
tunnel, rerun the port-forward; the Helm installation remains in the
cluster.

## Cloudflare Headlamp Proxy (alternative access path)

A fourth way to reach Headlamp, independent of the SSH tunnel and
`kubectl port-forward` above: `module.cloudflare_headlamp_tunnel` (in
`main.tf`) provisions a second, independent Cloudflare Tunnel that
publishes the Headlamp UI at a public hostname
(`cloudflare_headlamp_tunnel_hostname`, default `k8admin.cranoaklabs.org`),
fronted by its own Cloudflare Access application/policy (email allowlist,
separate from the API tunnel's).

Requires Headlamp already installed (previous section).

**Key difference from the SSH/API tunnel:** that tunnel's `cloudflared`
runs as a systemd service *on the host*, proxying raw TCP to
`127.0.0.1:6443`. This tunnel's `cloudflared` runs *inside the cluster* —
a Kubernetes Deployment (`ansible/roles/headlamp_cloudflare_tunnel`,
applied via `kubectl` on the control-plane node, same way as
`argocd_prometheus_app`) — because its ingress target,
`http://headlamp.kube-system.svc.cluster.local:80`, is only reachable
from inside the pod network. The connector gets no Kubernetes RBAC and
has `automountServiceAccountToken: false` (see
`3-cloudflare-kubectl-proxy/cloudflare-proxies/CLOUDFLARE_REFACTOR.md`,
"Option A: Cloudflare Tunnel + Access email PIN").

Defense in depth: Cloudflare Access gates entry at the edge
(email-allowlist policy), and `origin_request.access` on the tunnel's
ingress rule makes `cloudflared` itself independently validate the
`Cf-Access-Jwt-Assertion` header before forwarding to Headlamp.

**Two separate authorization layers:** passing Cloudflare Access does not
log a user into Kubernetes. Headlamp still requires its own token login
(see above) — its service account has `cluster-admin`, so keep
`cloudflare_headlamp_access_allowed_emails` limited to approved
administrators.

### One-time setup

Requires `cloudflare_team_name` (the `<team-name>` in
`<team-name>.cloudflareaccess.com` — Zero Trust > Settings > Custom
Pages, or your team's Access login page URL),
`cloudflare_headlamp_tunnel_hostname`, and
`cloudflare_headlamp_access_allowed_emails` (see
`terraform.tfvars.example`), in addition to the
`cloudflare_account_id`/`cloudflare_zone_id`/`cloudflare_api_token`
already set up for the SSH/API tunnel above.

```bash
source ./setenv.sh
tofu apply tfplan   # provisions the second tunnel, DNS record, and Access app/policy

ansible-playbook -i ansible/inventory.ini ansible/cloudflare-headlamp-tunnel.yml
```

The Ansible run templates a Namespace/Secret/Deployment manifest and
applies it with `kubectl` on the control-plane node. The tunnel token is
written to
`ansible/host_vars/<hostname>/cloudflare-headlamp-tunnel.yml` (gitignored,
never committed) and only ever lives in a Kubernetes Secret in-cluster —
it is never placed in `inventory.ini` or on the workstation.

### Every session

No tunnel process or kubeconfig edit needed on the workstation — just
open a browser:

```text
https://k8admin.cranoaklabs.org
```

Cloudflare Access prompts for an email one-time PIN (only addresses in
`cloudflare_headlamp_access_allowed_emails` are allowed through), then
Headlamp's own token login screen appears — generate a token the same
way as the SSH-tunnel-port-forward path above:

```bash
kubectl --kubeconfig ~/.kube/oci-k3s-config -n kube-system \
  create token headlamp --duration=1h
```

## Appendix: Bastion Cost and Architecture Notes

### OCI Bastion Costs

| Resource                    | Cost |
| --------------------------- | ---- |
| Bastion service              | $0   |
| Bastion creation             | $0   |
| Bastion sessions             | $0   |
| SSH tunnels through Bastion  | $0   |
| Idle Bastion                 | $0   |

### What Bastion Access Replaces

- A self-managed jump server
- Manual SSH tunnel solutions for reaching a private IP
- (If you later go private-IP-only — see below) public SSH exposure on the control-plane

### What Might Still Cost Money

| Resource                               | Potential Cost |
| -------------------------------------- | -------------- |
| Compute instance (control-plane)       | Yes            |
| Worker nodes                           | Yes            |
| Block volumes                          | Yes            |
| Load balancer                          | Yes            |
| Network egress                         | Possible       |
| Public IPs (depending on OCI policies) | Possible       |

### Before Going Private-IP-Only (not done yet)

Removing the control-plane's public IP entirely would need one remaining
prerequisite (the Ansible wiring is already done):

- **Egress path.** `modules/oci-shared-network/network.tf` currently only
  has an Internet Gateway, which only benefits instances that *have* a
  public IP. Removing the public IP with no NAT Gateway or Service
  Gateway means no apt updates, no k3s install script, no container image
  pulls — nothing. A NAT Gateway is billed per GB; a Service Gateway is
  free but OCI-services-only (no general internet). This repo
  intentionally keeps the public IP for now specifically to avoid that
  NAT Gateway cost.
- ~~**Ansible wiring.**~~ Done: `ansible/inventory.ini`'s `ansible_host` is
  the control plane's *private* IP, and `bastion-connect.sh` patches
  `ansible_ssh_common_args` with a live session's `ProxyCommand` before
  every Ansible run — validated via the full `cluster-bootstrap.yml` run
  and the Headlamp install/tunnel test.

Treat the target-architecture diagram below as aspirational, not the
current state — the public IP is still present (kept for egress), so
this isn't private-IP-only yet, just Bastion-preferred-for-access:

```text
Cloudflare
    ↓
Application Traffic

K3s Control Plane
    Private IP Only

K3s Workers
    Private IP Only

OCI Bastion
    Administrative Access

Laptop
    ↓
    SSH
    kubectl
    helm
```

### Comparison to AWS SSM

| Feature                 | OCI Bastion | AWS SSM  |
| ----------------------- | ----------- | -------- |
| No public SSH required  | ✅          | ✅       |
| No jump box required    | ✅          | ✅       |
| Uses native SSH tooling | ✅          | Optional |
| Port forwarding         | ✅          | ✅       |
| SSH key based           | ✅          | Optional |

### Bottom Line

For this lab, OCI Bastion effectively replaces a public IP used for
administration, a jump server, and manual SSH tunnels — while the
control-plane can (eventually, once the NAT Gateway trade-off above is
made) be kept completely private.

## Troubleshooting

### Cilium Hubble Troubleshooting

```bash
kubectl -n kube-system get pods -o wide | egrep 'hubble|cilium'
kubectl -n kube-system describe pod -l k8s-app=hubble-relay
kubectl -n kube-system logs deploy/hubble-relay --tail=120

kubectl -n kube-system exec ds/cilium -- cilium status
kubectl -n kube-system exec ds/cilium -- cilium service list | sed -n '1,120p'
```

### Cloud-init and first boot

```bash
cloud-init status --long
sudo tail -n 120 /var/log/cloud-init-output.log
sudo tail -n 120 /var/log/user-data-k8s.log
sudo journalctl -u cloud-final --no-pager -n 120
```

### k3s service and live config

```bash
sudo systemctl cat k3s
sudo cat /etc/systemd/system/k3s.service.env
sudo cat /etc/rancher/k3s/config.yaml
sudo journalctl -u k3s -n 120 --no-pager
```

### Common recovery path for a broken control plane

If the k3s install state is stale or conflicting:

```bash
ssh -i ~/.ssh/id_ed25519 ubuntu@$(tofu output -json control_plane_public_ips | jq -r '.[0]') 'sudo /usr/local/bin/k3s-uninstall.sh'
cd ansible && ansible-playbook -i inventory.ini cluster-bootstrap.yml --limit control_plane
```

### DNS and service-routing checks

If `coredns` or service-backed pods cannot reach `10.43.0.1`, run from `ansible/`:

```bash
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system describe pod -l k8s-app=kube-dns'
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system logs deploy/coredns --tail=100'
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system logs ds/cilium --tail=100'
```

This module expects Cilium to own service routing. If cluster service IPs
are unreachable, confirm the k3s config still disables `kube-proxy` and
that Cilium is healthy.

### Ansible notes

- `ok` means the target already matched the desired state.
- `changed` means a task ran and modified something, or a shell command executed remotely.
- `skipping` usually means a `when` condition evaluated false or the task was not needed.
- `failed` is the actual blocker.

### SSH and inventory issues

If direct SSH works but Ansible does not:

1. confirm `ansible/inventory.ini` points to the correct host and SSH key
2. confirm your private key matches the public key passed through OpenTofu
3. rerender `inventory.ini` with `tofu apply` if the host was rebuilt
