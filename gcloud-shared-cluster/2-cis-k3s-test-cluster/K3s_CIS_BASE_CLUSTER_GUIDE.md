# K3s Cluster on Google Cloud


This directory provisions a single Compute Engine control-plane VM from the
Rocky Linux 9 K3s image, renders an Ansible inventory, and bootstraps K3s and
Cilium. Rancher (with Cilium ingress). 

## Index

- [Create controlplane instance](#step-3-1-create-controlplane-instance)
- [Bootstrap k3s cluster](#step-2-bootstrap-the-cluster-with-ansible)
- [Install Headlamp](#step-3-install-headlamp)
- [Install Argocd](#step-4-install-argo-cd)
- [Connect Github To Argocd](#step-4-connect-argo-cd-to-the-github-repository-ssh)
- [Install Prometheus & Grafana via Argo CD](#step-5-install-prometheus--grafana-via-argo-cd)

# Step 3-1: Create Controlplane Instance

Current sizing: `e2-standard-4` (16 GB RAM) with a 30 GB boot disk — required
for Rancher + the LLM workloads. The VM's external IP `<PUBLIC_IP>` is a
reserved static address (`k3s-vm-ip`, us-east1), so it survives stop/start and
resizes, which keeps the Rancher hostname stable.

>NOTE: current implementation is not using static public ip. To fix tofu state

```bash
cd 3-cis-k3s-test-cluster

source setenv-tofu.sh
tofu init
tofu plan -out=tfplan
tofu apply tfplan
tofu output # should be fixed
```

OpenTofu writes the Ansible inventory to `inventory.ini`. Review the outputs:

```bash
tofu output
ansible-inventory -i inventory.ini --list
ansible -i inventory.ini control_plane -m ping
```

### Simple Cli Checks

The GCP and OCI flows share the same high-level Ansible sequence:

1. Prepare the node (`cluster-bootstrap.yml`: node_prep, k3s_server, cilium_install).
2. Install Rancher behind the Cilium ingress (`rancher-install.yml`).
3. Install the LLM stack (`llm-install.yml`: Ollama + Gemma, vLLM OpenAI endpoint).

The GCP Terraform stack and `gcloud compute` commands replace OCI provisioning
and OCI CLI operations. The GCP `node_prep` role uses Rocky Linux `dnf` and
systemd tasks; the OCI role uses Ubuntu-specific preparation.

The shared VPC and subnet are managed by [../../1-base-network/](../../1-base-network/).

Current sizing: `e2-standard-4` (16 GB RAM) with a 30 GB boot disk — required
for Rancher + the LLM workloads. The VM's external IP `<PUBLIC_IP>` is a
reserved static address (`k3s-vm-ip`, us-east1), so it survives stop/start and
resizes, which keeps the Rancher hostname stable.

>NOTE: current implementation is not using static public ip. To fix tofu state


## Prerequisites

- `gcloud` authenticated to project `<PROJECT_ID>`
- OpenTofu 1.9 or newer
- Ansible with the `community.general` collection
- `~/.ssh/id_ed25519` and its matching public key, or matching paths exported
  in `TF_VAR_private_key_path` and `TF_VAR_public_key_path`

The Tofu stack uses bucket = "cranoak-org-tofu-state" for state with seperate prefixes to have seperate states for each component.

## Step 1. Provision the GCP VM

Run from this directory:

```bash
source setenv-tofu.sh
tofu init
tofu plan -out=tfplan
tofu apply tfplan
```

OpenTofu writes the Ansible inventory to `inventory.ini`. Review the outputs:

```bash
tofu output
ansible-inventory -i inventory.ini --list
ansible -i inventory.ini control_plane -m ping
```

Use the GCP CLI to inspect and manage the instance:

```bash
export PROJECT_ID="$(tofu output -raw project_id)"
export INSTANCE_NAME="$(tofu output -raw instance_name)"
export ZONE="$(tofu output -raw zone)"
export CONTROLPLANE_IP="$(tofu output -raw public_ip)"

```
>NOTE: Stopping the VM/Controlplane will most likely change pubic ip

![alt text](./image-tf-refresh.png)

```bash
export CONTROLPLANE_IP="$(gcloud compute instances describe k3s-vm --project="$PROJECT_ID" --zone="$ZONE" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"

echo $CONTROLPLANE_IP
```

## VM lifecycle: check status, stop, start

```bash
gcloud compute instances stop "$INSTANCE_NAME" --project="$PROJECT_ID" --zone="$ZONE"
gcloud compute instances start "$INSTANCE_NAME" --project="$PROJECT_ID" --zone="$ZONE"
```

>NOTE: current IP is not static. run tofu apply  update inventory.ini and tofu state

The external IP is a reserved static address, so it survives stop/start and
`inventory.ini` stays valid. K3s and all workloads come back automatically
after a start — give Rancher a few minutes to roll out. If the VM was
*rebuilt* (not just restarted) its SSH host key changes; remove the old entry:

#### gcloud cli checks

See [gcloud cli commands ](../gcloud-cli-checks.md) contains start, stop vm and other gcloud checks

- ssh to vm
- start and stop vm 


## Step 2. Bootstrap the cluster with Ansible

The base-cluster playbook runs `node_prep`, `k3s_server`, and `cilium_install`
in that order:

```bash
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --syntax-check
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml
```

The K3s binary is already installed in the Packer image. The `k3s_server` role
checks the image binary and reports its version, then runs the K3s installer to
configure the server without downloading or replacing that binary. If
`k3s_version` is set in `ansible/group_vars/kube_cluster.yml`, the role also
requires it to match the image.

Useful focused runs:

```bash
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --limit control_plane
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --tags node_prep
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --tags k3s_server
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --tags cilium
```

The K3s configuration disables Flannel, kube-proxy, servicelb, and Traefik so
Cilium owns the CNI and service-routing functions.

## 3. Validate cluster health

```bash
ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s --version'
ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s kubectl get nodes -o wide'
ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s kubectl get pods -A'
ansible -i inventory.ini control_plane -b -m command -a 'systemctl is-active k3s'
```

Healthy baseline:

- The control-plane node reports `Ready`.
- The Cilium pod is `Running`.
- One of the two Cilium operator replicas may remain `Pending`: both request
  the same host ports, and a single node cannot schedule both. The running
  replica is sufficient for this single-node lab; use multiple nodes for HA.
- CoreDNS, metrics-server, local-path-provisioner, and Hubble components become
  healthy after startup.

For startup-script or K3s diagnostics:

```bash
ansible -i inventory.ini control_plane -b -m command -a 'journalctl -u k3s -n 120 --no-pager'

rocky@$CONTROLPLANE_IP 'sudo journalctl -u google-startup-scripts.service -n 120 --no-pager'

```

#### Access the Kubernetes API and web UIs

Copy the node's kubeconfig to a GCP-specific local path:

```bash
export CONTROLPLANE_IP="$(tofu output -raw public_ip)"
ssh rocky@$CONTROLPLANE_IP 'sudo kubectl get nodes'

mkdir -p "$HOME/.kube"

scp -i "$TF_VAR_private_key_path" \
  "${TF_VAR_ssh_user:-rocky}@${CONTROLPLANE_IP}:/home/${TF_VAR_ssh_user:-rocky}/.kube/config" \
  "$HOME/.kube/gcp-k3s-config"
chmod 600 "$HOME/.kube/gcp-k3s-config"
ll ~/.kube/gcp-k3s-config
-rw-------  1 david david 2941 Dec  7 13:16 gcp-k3s-config
```

Edit the copied kubeconfig and change the cluster server to:

```yaml
server: https://127.0.0.1:6443
tls-server-name: k3s-vm
#tls-server-name: controlplane-01
```

In the copied kubeconfig, set the cluster server to
`https://127.0.0.1:6443` and add `tls-server-name: k3s-vm` to the cluster
entry. The server certificate includes the control-plane hostname.

Open a tunnel in one terminal:

```bash
ssh  -L 6443:127.0.0.1:6443 rocky@$CONTROLPLANE_IP 
ssh -i ~/.ssh/id_ed25519 -L 6443:127.0.0.1:6443 rocky@$CONTROLPLANE_IP 
```

Then use the kubeconfig in another terminal:

```bash
export KUBECONFIG="$HOME/.kube/gcp-k3s-config"
kubectl get nodes -o wide
kubectl get pods -A


kubectl proxy --port 8888
```

The local proxy is available at `http://127.0.0.1:8888`. For example, the
Hubble UI URL is:

```text
http://127.0.0.1:8888/api/v1/namespaces/kube-system/services/hubble-ui:http/proxy/
```

### Step 3 Install Headlamp

### Ansible role

The `headlamp_install` role (`ansible/roles/headlamp_install/`) installs
Headlamp. It runs automatically as part of `cluster-bootstrap.yml`, tagged
`headlamp`, alongside `monitoring_install` and `kube_bench`. To install or
upgrade Headlamp on its own, without re-running the rest of bootstrap:

```bash
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --tags headlamp
```

The role adds/updates the Headlamp Helm repository and runs
`helm upgrade --install` with `service.type=ClusterIP` and
`ingress.enabled=false`, using the control-plane's own
`/etc/rancher/k3s/k3s.yaml` kubeconfig on the VM — it does not need your
local kubeconfig. The chart version comes from `headlamp_chart_version` in
`ansible/group_vars/kube_cluster/vars.yml`.

####  Check k3s and headlamp
```bash

ssh rocky@$CONTROLPLANE_IP 'sudo kubectl -n kube-system rollout status deployment/headlamp --timeout=60s'

ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s kubectl -n kube-system rollout status deployment/headlamp --timeout=60s'

```

#### Access Headlamp UI

Requires ssh tunnel
```bash
echo "ssh  -L 6443:127.0.0.1:6443 rocky@$CONTROLPLANE_IP"
```

### Access Headlamp UP


```bash
##SSH tunnel is needed for local kubectl
kubectl -n kube-system port-forward --address 127.0.0.1 svc/headlamp 8081:80
```

Open [http://127.0.0.1:8081](http://127.0.0.1:8081) on the workstation.

Generate a short-lived login token in another terminal and paste it into
Headlamp's token login screen:

```bash
kubectl -n kube-system create token headlamp --duration=1h
```

Treat the token as a password; do not commit or share it. Generate a new
token when it expires. No permanent service-account token Secret is needed.

Validate the UI from the machine running the port-forward:

```bash
curl --fail --silent --show-error -o /dev/null \
  -w 'Headlamp HTTP %{http_code}\n' http://127.0.0.1:8081/
Headlamp HTTP 200
```
---

#### Headlamp Login 
![alt text](image-headlamp.png)

#### Headlamp UI
![alt text](image-1.png)

### Step 4: Install Argo CD

## SEE [Argcd Setup & configuration](./ARGOCD-CONFIG.md)

>NOTE Argo Setup is big with screen shots for github and argocd

Install Argo CD only after the base cluster checks are clean.

```bash
ansible-playbook -i inventory.ini ansible/argocd-install.yml --syntax-check
ansible-playbook -i inventory.ini ansible/argocd-install.yml
```

Quick validation:

```bash
ansible -i inventory.ini control_plane -b -m shell -a 'kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml -n argocd get pods -o wide'
ansible -i inventory.ini control_plane -b -m shell -a 'kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml -n argocd get svc'
ansible -i inventory.ini control_plane -b -m shell -a 'kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d; echo'
```

#### Run kube proxy

```bash
kubectl --kubeconfig ~/.kube/gcp-k3s-config -n argocd \
  port-forward --address 127.0.0.1 svc/argocd-server 8082:80

- Argocd URL `http://127.0.0.1:8082`

### Get the Argocd initial password:
```bash
kubectl -n argocd \
	get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

Login:

- username: `admin`
- password: output from `argocd-initial-admin-secret`

#### Stoping process

```bash
# To stop
ps -elf|grep 8888

kill -9 <process id>

# Return just process id
PID=$(ps -elf|grep "kubectl proxy"|grep -v "grep"|awk '{print $4}')
kill -9 $PID
```

## Step 4: Connect Argo CD to the GitHub Repository (SSH)

Argo CD Applications (including the Prometheus/Grafana stack in Step 6) pull their manifests from this GitHub repository.  

> ⚠️  DO NOT GENERATE KEY INTO THIS REPO.  The pattern below uses ~/.ssh with the rest of the ssh keys

### Step 4.1 — Generate a dedicated SSH keypair for Argo CD

Run this on your workstation (from this directory):

```bash
# ssh-keygen -t ed25519 -C "argocd" -f argocd-git
ssh-keygen -t ed25519 -C "argocd" -f ~/.ssh/argocd-git
```

This creates:

- `argocd-git` → **private key** (goes into Argo CD — never commit this)
- `argocd-git.pub` → **public key** (goes into GitHub)

### Step 4.2 — Add the PUBLIC key to GitHub

**GitHub → Settings → SSH and GPG keys → Add SSH key**

Fill in:

- **Title:** `argocd`
- **Key type:** `Authentication Key`
- **Key:** paste the contents of `argocd-git.pub`gg

Click **Add SSH key**.

### Step 4.3 — Add the PRIVATE key to Argo CD

In the Argo CD UI: **Settings → Repositories**

![Argo CD Settings → Repositories](./argo1.png)

Click **+ Connect Repo**:

![Argo CD Connect Repo button](./argo2.png)

Choose connection method **SSH** and fill in:

- **Name (mandatory for Helm):** `oci-cka-gitops-vllm-internal` (a display label only — it does not need to match your GitHub username)
- **Project:** `default`
- **Repository URL:** `git@github.com:cranoaklabs/oci-cka-gitops-vllm-internal.git`
- **SSH Private Key Data:** paste the contents of `argocd-git` (**not** the `.pub` file)

![Argo CD Connect Repo via SSH form](./argo3.png)

Click **CONNECT**.

### Step 4.4 — Add GitHub's SSH known_hosts entry

Argo CD needs GitHub's SSH host key to trust the connection. Under **Settings → Repository certificates and known hosts**, add GitHub's fingerprint (from GitHub's published SSH key fingerprints, or `ssh-keyscan github.com`).

### Verify

**Settings → Repositories** should show the repo with a green **Successful** connection status. If it fails, check (in order): public key not added to GitHub, private key not pasted into Argo CD, repo URL not in SSH form (`git@github.com:...` not `https://...`), or a missing known_hosts entry.

## Step 5: Install Prometheus & Grafana via Argo CD

### Deployment model

The cluster already has Cilium and Argo CD from Steps 2–5. Monitoring is added without rebuilding the VM or rerunning the base cluster bootstrap.

- [prometheus/Chart.yaml](./prometheus/Chart.yaml) is the local Helm wrapper. It pins the upstream `kube-prometheus-stack` dependency, which includes Prometheus Operator, Prometheus, Grafana, kube-state-metrics and node exporter.
- [prometheus/values.yaml](./prometheus/values.yaml) contains this cluster's configuration and resource constraints, nested under `kube-prometheus-stack`.
- [prometheus/application.yaml](./prometheus/application.yaml) tells Argo CD to render that chart from `4-k3s-vllm/prometheus` on `main`.
- [ansible/argocd_prometheus_app.yml](./ansible/argocd_prometheus_app.yml) only bootstraps the Application and the Grafana credentials Secret. Argo CD — not Ansible or a local Helm install — owns the monitoring workloads in namespace `monitoring`.

Helm downloads the pinned upstream dependency; this repository owns the wrapper and overrides, not a fork of the upstream chart. Commit `Chart.lock`, but not the generated `prometheus/charts/` directory.

### Validate the chart locally before publishing

Argo CD reads GitHub, not uncommitted workstation files — review, commit and push any chart/values changes to `main` before running the bootstrap playbook.

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm dependency build prometheus
helm lint prometheus
helm template kube-prometheus-stack prometheus --namespace monitoring > /tmp/monitoring-rendered.yaml
ansible-playbook -i inventory.ini ansible/argocd_prometheus_app.yml --syntax-check
```

With the repo connected via SSH in Step 5, Argo CD can already reach a private repo — no further per-Application credential setup is needed. Allow outbound access from Argo CD to GitHub and the public Helm repository, and from nodes to container registries.

### Bootstrap the Argo CD Application

```bash
ansible-playbook -i inventory.ini ansible/argocd_prometheus_app.yml
```

The playbook waits for Argo CD, creates the `monitoring` namespace and a randomly generated `grafana-admin` Secret if absent, and applies the local Application manifest. Existing Grafana credentials are preserved on reruns. It then waits for the Application to become `Synced` and `Healthy`, or reports diagnostics and fails.

Argo CD pulls the Git-hosted chart and values, builds its Helm dependency and applies the rendered resources. Server-side apply accommodates the large Prometheus Operator CRDs. This Argo CD deployment will not appear in `helm list`: Helm is used for rendering, not to create a Helm release.

#### Check Argo Console For Sync

![Argo App Sync](./argo4-app-sync.png)

### Verify and access the consoles

```bash
export KUBECONFIG=~/.kube/gcp-k3s-config
kubectl -n argocd get application kube-prometheus-stack
kubectl -n monitoring get pods,svc,pvc
kubectl -n monitoring get prometheus
```

Expect `Synced` / `Healthy`, running monitoring pods and bound PVCs. Prometheus Operator creates the Prometheus StatefulSet, so inspect it as well as the Deployments.

Use the `kubectl proxy` URLs from the [Access Web UIs](#access-web-uis) section above:

<!-- - Grafana URL `http://127.0.0.1:8888/api/v1/namespaces/monitoring/services/http:kube-prometheus-stack-grafana:80/proxy/`
- Prometheus URL `http://127.0.0.1:8888/api/v1/namespaces/monitoring/services/http:kube-prometheus-stack-prometheus:9090/proxy/` -->

...or port-forward each in its own terminal:

```bash
kubectl --kubeconfig ~/.kube/gcp-k3s-config -n monitoring \
  port-forward svc/kube-prometheus-stack-grafana 3000:80
```

```bash
kubectl --kubeconfig ~/.kube/gcp-k3s-config -n monitoring \
  port-forward svc/kube-prometheus-stack-prometheus 9090:9090
```

Open Grafana at [http://127.0.0.1:3000](http://127.0.0.1:3000) and Prometheus at [http://127.0.0.1:9090](http://127.0.0.1:9090). Services stay `ClusterIP`; no public ingress is created. Grafana includes a Prometheus data source and Kubernetes dashboards.

Grafana username is `admin`. Retrieve its generated password:

```bash
kubectl --kubeconfig ~/.kube/gcp-k3s-config -n monitoring \
  get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

Do not commit or paste this password into Git. Prometheus has no login by default in this setup — keep access restricted to your tunnel. In Grafana, check **Explore** with the Prometheus source and query `up`; in Prometheus, check **Status > Targets** and investigate any unexpected down targets.

### Resource constraints and storage

The Helm values set CPU and memory requests/limits for Prometheus, Grafana, its sidecars and storage initializer, Prometheus Operator/config reloader, admission webhook jobs, kube-state-metrics and node exporter.

| Component              | CPU request / limit | Memory request / limit |
| ---------------------- | ------------------- | ---------------------- |
| Prometheus             | 200m / 750m         | 512Mi / 1536Mi         |
| Grafana main container | 100m / 300m         | 128Mi / 384Mi          |
| Each Grafana sidecar   | 10m / 50m           | 32Mi / 128Mi           |
| Prometheus Operator    | 50m / 200m          | 128Mi / 256Mi          |
| Config reloader        | 10m / 50m           | 32Mi / 64Mi            |
| Admission webhook job  | 10m / 100m          | 32Mi / 64Mi            |
| kube-state-metrics     | 30m / 100m          | 64Mi / 128Mi           |
| Node exporter          | 20m / 100m          | 32Mi / 64Mi            |

The default sizing in `terraform.tfvars.example` is an ARM64 `VM.Standard.A1.Flex` with **2 OCPUs and 12GiB RAM**. With two Grafana sidecars and one Prometheus config reloader, steady-state monitoring requests total **430m CPU / 960Mi RAM** and limits total **1600m CPU / 2688Mi RAM**. This excludes short-lived admission jobs and Grafana's storage initializer. Headroom is needed for k3s, Cilium, Argo CD and the OS; requests do not reserve the whole node and limits do not guarantee spare CPU when all workloads are busy. The VM is ARM64, so use multi-architecture upstream images rather than overriding them with amd64-only builds.

These are lab starting points, not a guarantee against OOMs for larger metric loads. Inspect `kubectl top pods -n monitoring` and OOM/restart events before tuning. Alertmanager is disabled because this step only installs monitoring and dashboards. Scraping and matching rules for the embedded k3s scheduler, controller manager and etcd, and the disabled kube-proxy, are also disabled.

Prometheus uses a 10Gi `local-path` PVC, two-day retention and an 8GB retention size. Grafana uses a 1Gi PVC. Both persist through pod restarts on the same VM, but local-path storage is not replicated, not a backup, and generally does not enforce the PVC capacity as a disk quota. Monitor free space on the host. Deleting/rebuilding the VM can lose the data. PVC resizing depends on the storage provisioner; changing a StatefulSet volume claim size is not a routine in-place Helm values update.

### Handle updates: Git push is the trigger

Edit the chart or values under `prometheus/`, validate, commit and push/merge to `main`. Argo CD detects the new revision during its periodic Git refresh, renders the chart and automatically syncs changed resources. A push to a different branch or uncommitted local edits will not deploy.

No GitHub Actions deployment job is required. Without an optional Argo CD GitHub webhook, Git polling is the trigger (normally within a few minutes). To request an immediate refresh after a push:

```bash
kubectl --kubeconfig ~/.kube/gcp-k3s-config -n argocd \
  annotate application kube-prometheus-stack argocd.argoproj.io/refresh=hard --overwrite
kubectl --kubeconfig ~/.kube/gcp-k3s-config -n argocd \
  get application kube-prometheus-stack -w
```

`selfHeal` reverts manual workload changes and `prune` removes resources removed from the desired manifests. Review deletions, especially storage and CRDs. Changes to `application.yaml` itself need the bootstrap playbook reapplied: the Application watches the Helm chart, not its own manifest as a workload.

For an upstream chart upgrade, change the pinned dependency in `Chart.yaml`, run `helm dependency update prometheus`, review `Chart.lock`, render/lint and commit both files together. Read the upstream upgrade notes and take appropriate backups first. To undo a values change, revert the Git commit and push; CRD/schema upgrades and data migrations may require more than a Git revert.

> Full standalone version of this install flow (same content, kept for reference): [INSTALL_PROM_GRAFANA_W_ARGO.md](./INSTALL_PROM_GRAFANA_W_ARGO.md).

---
 


## Troubleshooting

### Cilium Hubble Troubleshooting

```bash
kubectl -n kube-system get pods -o wide | egrep 'hubble|cilium' 
kubectl -n kube-system describe pod -l k8s-app=hubble-relay  
kubectl -n kube-system logs deploy/hubble-relay --tail=120"

k3s kubectl -n kube-system exec ds/cilium -- cilium status 
kubectl -n kube-system exec ds/cilium -- cilium service list | sed -n '1,120p'"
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
ssh -i ~/.ssh/id_ed25519 rocky@$(tofu output -json control_plane_public_ips | jq -r '.[0]') 'sudo /usr/local/bin/k3s-uninstall.sh'
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --limit control_plane
```

### DNS and service-routing checks

If `coredns` or service-backed pods cannot reach `10.43.0.1`:

```bash
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system describe pod -l k8s-app=kube-dns'
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system logs deploy/coredns --tail=100'
ansible -i inventory.ini control_plane -b -m shell -a '/usr/local/bin/k3s kubectl -n kube-system logs ds/cilium --tail=100'
```

This module expects Cilium to own service routing. If cluster service IPs are unreachable, confirm the k3s config still disables `kube-proxy` and that Cilium is healthy.

### Ansible notes

- `ok` means the target already matched the desired state.
- `changed` means a task ran and modified something, or a shell command executed remotely.
- `skipping` usually means a `when` condition evaluated false or the task was not needed.
- `failed` is the actual blocker.


## Recovery

If K3s state is stale or conflicting, uninstalling K3s removes the cluster's
local state. Use this only when you intend to reset the control plane:

```bash
ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s-uninstall.sh'
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --limit control_plane
```

If direct SSH works but Ansible does not, confirm that `inventory.ini` contains
the current public IP, the SSH user matches the injected public key, and the
private key path is correct.


### Uninstalling Components