# Step 3.1: Create Controlplane Instance

Current sizing: `e2-standard-4` (16 GB RAM) with a 30 GB boot disk — required for Rancher + the LLM workloads. The VM's external IP `<PUBLIC_IP>` is a reserved static address (`k3s-vm-ip`, us-east1), so it survives stop/start and resizes, which keeps the Rancher hostname stable.

>NOTE: current implementation is not using static public ip. To fix tofu state and ansible inventory just run tofu apply

## Run Tofu

```bash
cd 3-cis-k3s-test-cluster

source setenv-tofu.sh

# check google project setting
gcloud config get-value project

tofu init
tofu plan -out=tfplan
tofu apply tfplan
tofu output # should be fixed
```

OpenTofu writes the Ansible inventory to `inventory.ini`. Review the outputs:

### Build K3s Cluster

Ansible uses the inventory.ini file and requires ssh access

```bash
tofu output
ansible-inventory -i inventory.ini --list
ansible -i inventory.ini control_plane -m ping
```

### Simple Cli Checks

```bash
export PROJECT_ID="$(tofu output -raw project_id)"
export INSTANCE_NAME="$(tofu output -raw instance_name)"
export ZONE="$(tofu output -raw zone)"
export CONTROLPLANE_IP="$(tofu output -raw public_ip)"

ssh rocky@${CONTROLPLANE_IP} 'cat /etc/os-release'
```

### Deploy K3s Control Plane

#### Bootstrap K3s

After OpenTofu provisions the network, firewall rules, virtual machine, and Ansible inventory, Ansible is used to bootstrap the Kubernetes control plane.

The bootstrap process is divided into four phases:

##### Node Preparation

Prepares the Rocky Linux host for Kubernetes by configuring required operating system settings and dependencies.

```yaml
- name: Prepare k3s control-plane node
  hosts: control_plane
  become: yes
  roles:
    - role: node_prep
```


- Node Preparation
- Install K3s Control Plane
- Install Cilium CNI
- Install Headlamp
- Install Monitoring Stack
- Run kube-bench
- Validate Cluster

### cluster-bootstrap.yaml 

