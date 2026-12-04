# GCP K3s Golden Image & Infrastructure Pipeline

End-to-end Infrastructure-as-Code (IaC) pipeline for bootstrapping a Google Cloud Platform (GCP) project, networking foundation, and a CIS-audited, K3s-ready Rocky Linux 9 custom machine image while minimizing ongoing cloud storage costs.

## Repository Structure

```text
.
├── 0-project/                        # OpenTofu: GCP project creation, APIs, and GCS state bucket
├── 1-rocky9-ansible-packer-cis-image/ # Packer + Ansible: Rocky Linux 9 CIS baseline image
├── 2-base-network/                   # OpenTofu: VPC, subnets, and firewall rules
├── 3-k3s-image-builder/              # OpenTofu: OpenSCAP scan, K3s binary staging & final image bake
├── GCLOUD.md                         # GCP CLI and image command reference
├── README_GCLOUD_BASE_CLUSTER.md     # Architectural notes for the base cluster
└── gcloud-setup.md                   # Local gcloud CLI installation and ADC setup guide
```

## Steps.

Each directory has a guide.  Follow the numbers 0,1 ... as ther is a dependancy order

## Post Deployment Validations Steps


### 0-project

Project exists. Test it

```bash
cd 0-project
. setenv-tofu-project.sh 

tofu output 

tofu state list
google_project.this
google_project_service.enabled["compute.googleapis.com"]
google_project_service.enabled["storage.googleapis.com"]
google_storage_bucket.state[0]
```

### 1-base-network

```bash
cd ../1-base-network/

. setenv-tofu.sh 

tofu state list
module.base_network.google_compute_network.main
module.base_network.google_compute_subnetwork.public

```

### 1-rocky9-ansible-packer-cis-image

>NOTE:  The goal is to show ansible and packer.  CIS remediation is later and focused on k3s

```bash

gcloud compute images list \
  --project="<gcloud project id>" \
  --filter="family=rocky9-cis"
```

## k3s-rancher 

This is a large implementations.


