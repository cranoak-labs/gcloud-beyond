# gcloud cli checks and commands

## Index

- [0-create-project](#0-create-project)
- [1-Base-Network](#1-base-network)
- [2-rocky image-](#2-rocky-image)
- [3-CIS-K3s-TEST-CLUSTER](#3-cis-k3s-test-cluster)

### 0-create-project
# Set Project

```bash
# Change if your VM is in a different zone
export ZONE="us-east1-b"
export PROJECT_ID="cranoak-share-platform"
export PROJECT_ID="cranoak-share-platform"
export PROJECT_NAME=$(
  gcloud projects describe "$PROJECT_ID" \
    --format="value(name)"
)

echo "Project ID:   $(gcloud projects describe "$PROJECT_ID" --format='value(projectId)')"
echo "Project Name: $(gcloud projects describe "$PROJECT_ID" --format='value(name)')"
echo "Project Num:  $(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"

gcloud config set project "$PROJECT_ID"
gcloud config get-value project
```

# List Projects Matching Prefix

```bash
gcloud projects list \
  --filter="projectId~'^${G_PROJECT_PREFIX}-'"
```

# List Buckets in Project

```bash
gcloud storage buckets list \
  --project "$PROJECT_ID"
```

# Set Terraform/OpenTofu State Bucket

```bash
export STATE_BUCKET="cranoak-org-tofu-state"
```

# List Contents of State Bucket

```bash
gcloud storage ls \
  "gs://${STATE_BUCKET}"

# recursive
gcloud storage ls --recursive "gs://${STATE_BUCKET}"

# detailed long
gcloud storage ls --long --recursive "gs://${STATE_BUCKET}"
```

### 1-Base-Network

```bash
gcloud compute networks list \
  --project "$PROJECT_ID"

# Subnets
export NETWORK="cranoak-share-platform-vpc" 

gcloud compute networks subnets list \
  --filter="network:${NETWORK}" \
  --project "$PROJECT_ID"

```

## 2-Rocky-Image

```bash
gcloud compute images list \
  --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --format='table(name,family,status,creationTimestamp)'
```

# Check an image's billable size

```bash
gcloud compute images describe "$IMAGE_NAME" \
  --project="$PROJECT_ID" \
  --format='value(name,diskSizeGb,archiveSizeBytes)'
```

# Delete old images, keeping the most recent N (default: 1)

Each `packer build` creates a new image in the `rocky9-k3s-base` family and
leaves older ones in place, which keeps billing for their storage. Prune them
periodically:

```bash
export KEEP=1
gcloud compute images list --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --sort-by='~creationTimestamp' \
  --format='value(name)' | tail -n +$((KEEP + 1)) | \
  xargs -r -I{} gcloud compute images delete {} --project="$PROJECT_ID" --quiet
```

### 3-cis-k3s-test-cluster

#### Check VMS

```bash
openscap-scan  us-east1-b  n2-standard-4               10.10.0.3    34.24.83.71  RUNNING

```
>NOTE: Stopping the VM/Controlplane will most likely change pubic ip

`tofu apply -refrsh-only`

```bash

export CONTROLPLANE_IP="$(gcloud compute instances describe k3s-vm --project="$PROJECT_ID" --zone="$ZONE" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"

ssh rocky@$CONTROLPLANE_IP 

echo $CONTROLPLANE_IP
# simple
gcloud compute instances list 

# with name filter
gcloud compute instances list \
  --project="$PROJECT_ID" \
  --filter='name=k3s-vm' \
  --format='table(name,zone,status,networkInterfaces[0].networkIP,networkInterfaces[0].accessConfigs[0].natIP)'
```

# Full detail on one instance (tags, machine type, boot image)

```bash
# Change if your VM is in a different zone
export ZONE="us-east1-b"

gcloud compute instances describe k3s-vm \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --format='value(name,status,machineType,tags.items,disks[0].licenses)'
```

#### Check Security Rule for ssh access

```bash
gcloud compute firewall-rules list \
  --project="$PROJECT_ID" \
  --filter='name=allow-ssh-k8s-api' \
  --format='table(name,network,sourceRanges.list(),targetTags.list(),allowed)'
```

# Confirm your current public IP matches the rule's source range

```bash
curl -4 -fsS https://ifconfig.me/ip
```

#### SSH access

```bash
# Change if your VM is in a different zone
export ZONE="us-east1-b"

gcloud compute ssh "rocky@k3s-vm" \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --ssh-key-file="$HOME/.ssh/id_ed25519"
```

# Get the VM's public IP directly, without reading tofu output

```bash
gcloud compute instances describe k3s-vm \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)'
```

#### Check State of controlplane vm (Running, Off/terminated)

>NOTE when instances are stoped the status will show terminated

```bash
gcloud compute instances describe k3s-vm \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --format='value(status)'
```

> Note: `TERMINATED` is the GCP status for a stopped-but-existing VM (disk
> retained, restartable with `instances start`) — despite the name, it is not
> deleted. `RUNNING` means powered on.

#### Turn on controlplane with cli

```bash
gcloud compute instances start k3s-vm \
  --project="$PROJECT_ID" \
  --zone="$ZONE"
```

#### Turn OFF controlplane with cli

```bash
gcloud compute instances stop k3s-vm \
  --project="$PROJECT_ID" \
  --zone="$ZONE"
```


#### Quick cli test node test

```bash
gcloud compute ssh "rocky@k3s-vm" \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --ssh-key-file="$HOME/.ssh/id_ed25519" \
  --command='sudo kubectl get nodes'
```

### K3s checks

```bash
export PROJECT_ID="$(tofu output -raw project_id)"
export INSTANCE_NAME="$(tofu output -raw instance_name)"
export ZONE="$(tofu output -raw zone)"
export CONTROLPLANE_IP="$(tofu output -raw public_ip)"

ssh rocky@${CONTROLPLANE_IP} 'sudo kubectl get nodes'

ssh -i "$TF_VAR_private_key_path" \
 "${TF_VAR_ssh_user:-rocky}@${CONTROLPLANE_IP}" \
 'sudo kubectl -n kube-system rollout status deployment/headlamp --timeout=60s'

# check cluster
gcloud compute ssh "${TF_VAR_ssh_user:-rocky}@$INSTANCE_NAME" \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --command='sudo journalctl -u google-startup-scripts.service -n 120 --no-pager'

```

ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s kubectl -n kube-system rollout status deployment/headlamp --timeout=60s'