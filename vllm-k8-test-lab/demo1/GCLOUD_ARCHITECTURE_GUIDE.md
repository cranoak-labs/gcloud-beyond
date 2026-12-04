# GCP Multi-Stage Platform & AI Architecture Guide (`gcloud/`)

This guide documents the progressive deployment architecture inside `gcloud/`—moving from foundational GCP project governance and shared networking (`10.200.0.0/16`) to containerized workloads on Compute Engine (**Stage 1**) and a multi-cluster **Rancher + vLLM** management plane (**Stage 2**).

---

## 1. Directory Topology

```text
gcloud/
├── 0-project/                        # GCP Project baseline, API enablement, IAM & GCS state bucket setup
├── 1-base-network/                   # Shared VPC (10.200.0.0/16), public/private subnets, firewall & NAT rules
├── containers-on-vms/
│   └── stage1-vms-docker/            # Stage 1: GCE VM running Docker Compose (FastAPI, Prometheus, Postgres fallback)
└── k3s-rancher/
    ├── 1-rocky9-k3s-image-builder/   # Packer + Ansible + OpenSCAP CIS-hardened Rocky Linux 9 golden image
    └── stage2-k3s-cluster/           # Stage 2: Kubernetes cluster hosting Rancher, Loki/Grafana, Hubble UI & vLLM
```

### Multi-Cloud Network Context (`10.200.0.0/16`)
* **GCP Supernet (`1-base-network`):** `10.200.0.0/16` (primary workload subnet `10.200.0.0/24`)
* **Cross-Cloud Mesh Peers (WireGuard / Tailscale):**
  * **OCI Workload Cluster:** `10.0.0.0/16` (K3s + FastAPI + PostgreSQL + Grafana Alloy)
  * **AWS Workload Cluster:** `10.100.0.0/16` (K3s + Cilium + Secrets Manager + Bedrock integrations)
  * **GCP Management & AI Cluster:** `10.200.0.0/16` (Rancher + Liz + Loki/Grafana + Hubble UI + vLLM)

---

## 2. Layer-by-Layer Architecture

### Layer 0: Project Governance (`0-project/`)
* Bootstraps the GCP project, enables required APIs (`compute.googleapis.com`, `sqladmin.googleapis.com`, `servicenetworking.googleapis.com`, `iam.googleapis.com`), and configures the remote GCS OpenTofu state backend (`trial300-net`).

### Layer 1: Shared Network (`1-base-network/`)
* Provisions the shared VPC (`10.200.0.0/16`), primary subnet (`10.200.0.0/24`), Private Service Access peering (for Cloud SQL private IP connectivity), and firewall rules for SSH/IAP, HTTP/S, K3s API (`6443`), Cilium VXLAN/Geneve, and WireGuard/Tailscale mesh traffic.
* Downstream Stage 1 and Stage 2 OpenTofu stacks attach via `data "google_compute_network"` / `data "google_compute_subnetwork"` so network state stays decoupled from compute lifecycles.

---

## 3. Stage 1: Containers on VMs (`containers-on-vms/stage1-vms-docker/`)

Stage 1 demonstrates lightweight, production-disciplined container delivery on a single Compute Engine VM before introducing Kubernetes orchestration overhead.

```mermaid
flowchart LR
    GH["GitHub Actions CI"] -->|Push Image| GHCR["GitHub Container Registry (GHCR)"]
    GHCR -->|Pull Image| VM["GCE VM (10.200.0.24)<br/>Docker Compose"]
    subgraph VM_STACK["Docker Compose Stack"]
        API["FastAPI App<br/>(:8000 /metrics)"]
        PROM["Prometheus<br/>(:9090)"]
        PG_LOCAL["PostgreSQL Container<br/>(Fallback Profile)"]
    end
    PROM -->|Scrape /metrics| API
    API -->|Primary: Private IP| CSQL["Cloud SQL for PostgreSQL<br/>(db-f1-micro)"]
    API -.->|Fallback if unset/absent| PG_LOCAL
```

### CI/CD & Image Supply Chain (GitHub Actions → GHCR)
* **Build Pipeline:** On push to `main` (or version tags), GitHub Actions builds the multi-arch (`linux/amd64`, `linux/arm64`) FastAPI container image, runs unit/lint checks, and pushes signed images to **`ghcr.io/<org>/<repo>/fastapi`**.
* **VM Pull Authentication:** The GCE VM authenticates to `ghcr.io` using a read-only GitHub PAT (`read:packages`) injected at bootstrap and pulls immutable image digests via `docker compose pull && docker compose up -d`.

### Database Strategy: Managed Cloud SQL With Automatic Container Fallback
* **Managed Tier (`Cloud SQL for PostgreSQL`):** Note that GCP does not offer an "Always Free" permanent Cloud SQL tier, so Stage 1 uses a single-zone **`db-f1-micro`** instance (covered under GCP `$300` free-trial credits) attached over Private IP (`10.200.x.x`) with automated backups disabled for demo cost control.
* **Automatic Containerized PostgreSQL Fallback:**
  * If Cloud SQL is not provisioned (`enable_cloudsql = false` or `DATABASE_URL` is empty), the VM bootstrap automatically activates the Docker Compose `local-db` profile (`docker compose --profile local-db up -d`), launching a local `postgres:16-alpine` container backed by a persistent GCE PD volume and pointing FastAPI's `DATABASE_URL` to `postgresql://app:...@postgres:5432/appdb`.
  * This allows running Stage 1 at near-zero database cost outside trial periods without changing a single line of FastAPI application code.

### Observability in Stage 1
* **Prometheus** runs alongside FastAPI in Docker Compose, scraping FastAPI's `/metrics` endpoint (`prometheus-fastapi-instrumentator`) and node exporter host metrics.

---

## 4. Stage 2: Kubernetes Management & AI Plane (`k3s-rancher/`)

### K3s vs. RKE2 Recommendation for This Stack

| Criterion                         | **K3s (Recommended for Your Lab & Trial Budget)**                               | **RKE2 (Use When Compliance / FIPS Is Primary)**                                                 |
| :-------------------------------- | :------------------------------------------------------------------------------ | :----------------------------------------------------------------------------------------------- |
| **Control-Plane Memory Overhead** | **~512 MB – 1 GB RAM** (single binary, minimal footprint)                       | **~2 – 3 GB RAM** (runs full kube-apiserver, scheduler, controller-manager, etcd as static pods) |
| **GPU / vLLM Headroom**           | Leaves maximum system RAM & VRAM headroom for **vLLM** + **Rancher** + **Loki** | Consumes ~2 GB extra host RAM before workloads start                                             |
| **CIS Hardening & CKS Parity**    | Achieves CIS compliance                                                         |