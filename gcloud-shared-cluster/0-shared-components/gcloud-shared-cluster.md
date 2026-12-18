# Google Cloud Shared K3s Cluster

A single-node K3s cluster on Google Cloud, built in numbered, independently
consumable stages - each stage has its own OpenTofu state and (where
applicable) Ansible playbooks, and reads only the specific prior stages'
remote state it actually needs. This page is the cluster-wide landing page:
what exists, how it was built, and in what order. Each stage's own
`*.md` is the detailed runbook for that stage.

**Public repo**: this entire `PUBLIC-K3s-FULL-CLUSTER/` directory maps to
[cranoak-labs/gcloud-beyond](https://github.com/cranoak-labs/gcloud-beyond/tree/main/gcloud-shared-cluster)'s
`gcloud-shared-cluster/` folder (full docs/search at
[labs.cranoak.org](https://labs.cranoak.org)).

## Why the numbers matter: numbering = dependency order

Each stage directory's leading number is not cosmetic - it **is** the
build order, and it's enforced in code, not just convention:

- Stage `N`'s OpenTofu reads stage `<N`'s outputs via
  `data.terraform_remote_state` (project ID, zone, instance name, zone ID,
  tunnel ID, Gateway name, etc.) instead of hardcoding them.
- That means stage `N` **cannot be applied** until every stage before it
  has already been applied at least once - there's no state to read yet.
- Within the add-on stages (3-5), a *higher* number can still depend on a
  stage several numbers back, not just the one immediately before it -
  e.g. `5-cloudflare-mcp-waf` reads remote state from both
  `2-cis-k3s-test-cluster` (for the VM) and `3-cloudflare-admin-access`
  (for the shared Cloudflare zone/Gateway), skipping over `4-vllm`
  entirely at the OpenTofu level (it only depends on `4-vllm`'s
  *application-level* output - the `ollama`/`vllm` Kubernetes Services
  already existing - not its tofu state).
- Renumbering a stage means updating every doc/comment that names it, but
  **not** the OpenTofu remote-state prefixes themselves - those are
  descriptive names (`k3s-test-cluster`, `cloudflare-admin-access`,
  `vllm`, `cloudflare-mcp-waf`), deliberately independent of the
  directory's current number, so a renumber never requires re-keying any
  state.

## Build order

```mermaid
flowchart TD
    S0["0-shared-components<br/>GCP project + OpenTofu state bucket + shared VPC"]
    S1["1-rocky9-k3s-image-builder<br/>CIS-hardened Rocky 9 image + OpenSCAP scan"]
    S2["2-cis-k3s-test-cluster<br/>The k3s-vm control-plane + Cilium, Headlamp,<br/>monitoring, ArgoCD"]
    S3["3-cloudflare-admin-access<br/>Cloudflare Tunnel + wildcard DNS + Cilium Gateway<br/>+ Access-protected admin UIs"]
    S4["4-vllm<br/>Ollama + vLLM on the existing cluster"]
    S5["5-cloudflare-mcp-waf<br/>Public ollama/vllm routes, WAF Bearer-key guard"]

    S0 --> S1 --> S2 --> S3
    S2 --> S4 --> S5
    S3 --> S5
```

Each stage is its own directory with its own `setenv-tofu.sh` / tofu state
(all in the `cranoak-org-tofu-state` GCS bucket, under
`0-shared-platform-project/<stage>`) and reads prior stages via
`data.terraform_remote_state`, never by hardcoding another stage's values.

## What's live right now

### Platform foundation (stages 0-2)

| Stage | Provides |
| :---- | :------- |
| [0-shared-components](0-shared-components/0-create-project-shared/CREATE_PROJECT_GUIDE.md) | The `cranoak-share-platform` GCP project, the shared `cranoak-org-tofu-state` OpenTofu state bucket, and the shared VPC/subnet (CIS-aligned firewall rules, logging) every later stage attaches to or reads from (`0-create-project-shared` + `1-base-network-cis` subdirectories). |
| [1-rocky9-k3s-image-builder](1-rocky9-k3s-image-builder/IMAGE_BUILDER_GUIDE.md) | The CIS-hardened Rocky Linux 9 image (`rocky9-k3s-base` family, built with Packer + the Ansible Lockdown RHEL9-CIS role) that `2-cis-k3s-test-cluster`'s VM boots from, plus a separate OpenSCAP scan VM/stack to validate it. |
| [2-cis-k3s-test-cluster](2-cis-k3s-test-cluster/K3s_CIS_BASE_CLUSTER_GUIDE.md) | The single-node control-plane VM (`k3s-vm`) itself: K3s, Cilium CNI (kube-proxy replacement, Hubble, Gateway API), Headlamp, the Prometheus/Grafana monitoring stack, ArgoCD, and kube-bench scanning. Optional Rancher install exists but is not applied (`ansible/rancher-install.yml-norun`). |

### Add-on stages (3-5), each applied against the same `k3s-vm`

| Stage | Hostname(s) | Protection |
| :---- | :---------- | :--------- |
| [3-cloudflare-admin-access](3-cloudflare-admin-access/cloudflare-admin-access.md) | `argocd-admin.cranoak.org`, `grafana-admin.cranoak.org`, `headlamp-admin.cranoak.org` | Cloudflare Access (browser email-login) |
| [4-vllm](4-vllm/vllm.md) | *(internal only - `ollama`/`vllm` Services in the `llm` namespace)* | SSH + ClusterIP only, no public route yet |
| [5-cloudflare-mcp-waf](5-cloudflare-mcp-waf/cloudflare-mcp-waf.md) | `ollama.cranoak.org`, `vllm.cranoak.org` | WAF rule - `Authorization: Bearer <llm_api_key>` (no interactive login - see [cloudflare-waf-architecture-guide.md](5-cloudflare-mcp-waf/cloudflare-waf-architecture-guide.md) for why) |

All public hostnames share the **same** single Cloudflare Tunnel, the same
`*.cranoak.org` free-tier wildcard DNS record, and the same Cilium
`admin-gateway` Gateway built in stage 3 - stages 4 and 5 never create a
second tunnel, DNS record, or Gateway.

## Known limitations (see each stage's own doc for detail)

- CPU-only LLM inference (no GPU) - fine for the small demo models
  (`gemma3:270m`, `Qwen2.5-0.5B-Instruct`), not production-scale.
- `ollama`/`vllm`'s Bearer key is only checked at Cloudflare's edge, not at
  the origin - direct cluster access (SSH + ClusterIP) bypasses it.
- Rancher, in `2-cis-k3s-test-cluster`, is built but not applied.

---

## ROADMAP

### headlamp desktop access using wireguard to  the gcloud k3s clouster

### deploying custom fastapi app full lifecycle


#### Local Dev

- The fastapi app will be developed locally and use the two new gema and ollam llms through cloudflare.  
- adding second very small instance with docker to deploy to fastapi app
- keys will be stored in openboa which will be deployed in the k3s cluster but only accessible the new vm that will run the fastapi app running in a docker container
- create container in github using github actions add trivy scanning
