# OpenTofu setup

> **Historical reference:** This guide describes the prior trial300 stack.
> Use [README.md](README.md) for the current project, backend, and workflow.

Run all commands from the repository root with OpenTofu 1.9 or newer.

`tofu/1-base-network-and-compute/` is this stack's OpenTofu root.

##  Tofu Backend

The network and compute modules share a Google Cloud Storage backend located in:

- Bucket: `$PROJECT_ID-tofu-state`
- Prefix: `lab`
- Workspace: `default`

The resulting state path is:

`gs://$PROJECT_ID-tofu-state/lab/default.tfstate`

Before running `tofu init`, ensure the bootstrap `0-project` stack has been applied and the bucket exists.

Also ensure the desired Google Cloud project is active:

```bash
gcloud config set project $PROJECT_ID
```

## Creating Compute and Network

> NOTE: Set `instance_count = 0` to create only the VPC network resources and skip VM creation. Values greater than `0` create the requested number of compute instances.

```bash
cd trial300/0.1-mostly-free-gcloud-demos/1-vpc-vms-containers/

source setenv-tofu.sh
tofu init
tofu plan -out=tfplan
tofu apply tfplan
```

### Manage Instances

```bash
export PROJECT_ID="$(tofu output -raw project_id)"
export INSTANCE_NAME="$(tofu output -raw instance_name)"
export ZONE="$(tofu output -raw zone)"
export CONTROLPLANE_IP="$(tofu output -raw public_ip)"

gcloud compute instances list
gcloud compute instances list \
  --project $PROJECT_ID

# describe instances
gcloud compute instances describe $INSTANCE_NAME \
  --zone us-east1-b

gcloud compute instances stop $INSTANCE_NAME \
  --zone us-east1-b

gcloud compute instances start k3s-control-plane \
  --zone us-east1-b

# restart
gcloud compute instances reset $INSTANCE_NAME \
  --zone us-east1-b

## SSH INTO
gcloud compute ssh $INSTANCE_NAME \
  --zone us-east1-b

# non publick IP using Google IAP
gcloud compute ssh $INSTANCE_NAME \
  --zone us-east1-b \
  --tunnel-through-iap

## external IP
gcloud compute instances list \
  --format="table(name,networkInterfaces[0].accessConfigs[0].natIP)"

```

## Billing

```bash
gcloud billing accounts list
gcloud beta billing projects describe $PROJECT_ID

```

- [GCLOUD CLI CHECKS](#gcloud-cli-checks)

### Add the ADC quota-project setup






Since you just discovered it was required for backend access, I'd add it to the one-time setup:

```bash
gcloud auth login
gcloud auth application-default login

gcloud auth application-default set-quota-project \
  $PROJECT_ID

source tofu/1-base-network-and-compute/setenv-tofu.sh

gcloud services enable compute.googleapis.com storage.googleapis.com \
  --project="$TF_VAR_project_id"
```

## Lab VM Guardrails

| Setting               | Value                                                             | Reason                                                                                                     |
| --------------------- | ----------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| Maximum VMs           | `instance_count <= 1`                                             | Prevents accidental multi-node deployments and keeps the lab inexpensive.                                  |
| vCPUs                 | 2 maximum                                                         | Limits Compute Engine costs while providing enough resources for Docker, Ansible, and k3s experimentation. |
| Memory                | 16 GB maximum                                                     | Prevents oversized instances and unexpected charges.                                                       |
| Default Machine Type  | `e2-standard-2`                                                   | Balanced CPU and memory configuration suitable for this lab.                                               |
| Allowed Machine Types | `e2-standard-2`, `e2-highmem-2`, `n2-standard-2`, `n1-standard-2` | Restricts deployments to a small set of validated instance types.                                          |
| Default Region        | `us-east1`                                                        | Eligible for Google Cloud Free Tier resources and geographically close to the US East Coast.               |
| Public SSH Access     | Operator IP only (`TF_VAR_my_ip`)                                 | Limits SSH access to the current workstation.                                                              |
| State Storage         | `gs://$PROJECT_ID-tofu-state`                                     | Centralized OpenTofu state storage for the lab.                                                            |

### Cost Expectations

This lab is designed to stay within low-cost experimentation limits:

- A single `e2-standard-2` VM typically represents the baseline cost profile.
- `e2-highmem-2`, `n1-standard-2`, and `n2-standard-2` are generally more expensive than the default.
- Storage, external IP addresses, snapshots, and additional VMs increase costs.
- Setting `instance_count = 0` creates networking resources only and avoids VM costs entirely.

### Recommended Limits

- Keep `instance_count` between `0` and `1`.
- Stop or destroy VMs when not actively using the environment.
- Avoid creating additional disks, load balancers, or NAT gateways unless specifically testing those services.
- Review costs periodically in Google Cloud Billing.

---
| Machine Type  | vCPU | RAM    | Approx Cost/Month | Notes                         |
| ------------- | ---- | ------ | ----------------- | ----------------------------- |
| e2-standard-2 | 2    | 8 GB   | ~$49              | Recommended default           |
| e2-highmem-2  | 2    | 16 GB  | ~$66              | More memory                   |
| n2-standard-2 | 2    | 8 GB   | ~$71              | Newer generation, higher cost |
| n1-standard-2 | 2    | 7.5 GB | ~$70-$76          | Legacy generation             |


![alt text](image.png)

| Machine Type  | vCPU | RAM    | Approx Cost/Month | Notes                         |
| ------------- | ---- | ------ | ----------------- | ----------------------------- |
| e2-standard-2 | 2    | 8 GB   | ~$49              | Recommended default           |
| e2-highmem-2  | 2    | 16 GB  | ~$66              | More memory                   |
| n2-standard-2 | 2    | 8 GB   | ~$71              | Newer generation, higher cost |
| n1-standard-2 | 2    | 7.5 GB | ~$70-$76          | Legacy generation             |