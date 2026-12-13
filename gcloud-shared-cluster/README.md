# Google Cloud Shared K3s Cluster

## Detailed Docs at [labs.cranoak.org](labs.cranoak.org)

The labs.cranoak.org has full documentation for this cluster and is easier to navigate and searchable


##
A single-node K3s cluster on Google Cloud, built in numbered, independently
consumable stages - each stage has its own OpenTofu state and (where
applicable) Ansible playbooks, and reads only the specific prior stages'
remote state it actually needs. This page is the cluster-wide landing page:
what exists, how it was built, and in what order. Each stage's own
`*.md` is the detailed runbook for that stage.

## Build order

```mermaid
flowchart TD
    S0["0-create-project-shared<br/>GCP project + OpenTofu state bucket"]
    S1["1-base-network-cis<br/>Shared VPC, CIS-aligned networking"]
    S2["2-rocky9-k3s-image-builder<br/>CIS-hardened Rocky 9 image + OpenSCAP scan"]
    S3["3-cis-k3s-test-cluster<br/>The k3s-vm control-plane + Cilium, Headlamp,<br/>monitoring, ArgoCD"]
    S4["4-cloudflare-admin-access<br/>Cloudflare Tunnel + wildcard DNS + Cilium Gateway<br/>+ Access-protected admin UIs"]
    S5["5-vllm<br/>Ollama + vLLM on the existing cluster"]
    S6["6-cloudflare-mcp-waf<br/>Public ollama/vllm routes, WAF Bearer-key guard"]

    S0 --> S1 --> S2 --> S3 --> S4
    S3 --> S5 --> S6
    S4 --> S6
```

Each stage is its own directory with its own `setenv-tofu.sh` / tofu state
(all in the `cranoak-org-tofu-state` GCS bucket, under
`0-shared-platform-project/<stage>`) and reads prior stages via
`data.terraform_remote_state`, never by hardcoding another stage's values.

## What's live right now

### Platform foundation (stages 0-3)

| Stage                                                                           | Provides                                                                                                                                                                                                                                                                                         |
| :------------------------------------------------------------------------------ | :----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [0-create-project-shared](0-create-project-shared/CREATE_PROJECT_GUIDE.md)      | The `cranoak-share-platform` GCP project and the shared `cranoak-org-tofu-state` OpenTofu state bucket every later stage reads from/writes to.                                                                                                                                                   |
| [1-base-network-cis](1-base-network-cis/SHARED_NETWORK.md)                      | The shared VPC/subnet (CIS-aligned firewall rules, logging) every compute resource in later stages attaches to.                                                                                                                                                                                  |
| [2-rocky9-k3s-image-builder](2-rocky9-k3s-image-builder/IMAGE_BUILDER_GUIDE.md) | The CIS-hardened Rocky Linux 9 image (`rocky9-k3s-base` family, built with Packer + the Ansible Lockdown RHEL9-CIS role) that `3-cis-k3s-test-cluster`'s VM boots from, plus a separate OpenSCAP scan VM/stack to validate it.                                                                   |
| [3-cis-k3s-test-cluster](3-cis-k3s-test-cluster/K3s_CIS_BASE_CLUSTER_GUIDE.md)  | The single-node control-plane VM (`k3s-vm`) itself: K3s, Cilium CNI (kube-proxy replacement, Hubble, Gateway API), Headlamp, the Prometheus/Grafana monitoring stack, ArgoCD, and kube-bench scanning. Optional Rancher install exists but is not applied (`ansible/rancher-install.yml-norun`). |

### Add-on stages (4-6), each applied against the same `k3s-vm`

| Stage                                                                             | Hostname(s)                                                                           | Protection                                                                                                                                                                              |
| :-------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [4-cloudflare-admin-access](4-cloudflare-admin-access/cloudflare-admin-access.md) | `argocd-admin.cranoak.org`, `grafana-admin.cranoak.org`, `headlamp-admin.cranoak.org` | Cloudflare Access (browser email-login)                                                                                                                                                 |
| [5-vllm](5-vllm/vllm.md)                                                          | *(internal only - `ollama`/`vllm` Services in the `llm` namespace)*                   | SSH + ClusterIP only, no public route yet                                                                                                                                               |
| [6-cloudflare-mcp-waf](6-cloudflare-mcp-waf/cloudflare-mcp-waf.md)                | `ollama.cranoak.org`, `vllm.cranoak.org`                                              | WAF rule - `Authorization: Bearer <llm_api_key>` (no interactive login - see [cloudflare-waf-architecture-guide.md](6-cloudflare-mcp-waf/cloudflare-waf-architecture-guide.md) for why) |

All public hostnames share the **same** single Cloudflare Tunnel, the same
`*.cranoak.org` free-tier wildcard DNS record, and the same Cilium
`admin-gateway` Gateway built in stage 4 - stages 5 and 6 never create a
second tunnel, DNS record, or Gateway.

## Known limitations (see each stage's own doc for detail)

- CPU-only LLM inference (no GPU) - fine for the small demo models
  (`gemma3:270m`, `Qwen2.5-0.5B-Instruct`), not production-scale.
- `ollama`/`vllm`'s Bearer key is only checked at Cloudflare's edge, not at
  the origin - direct cluster access (SSH + ClusterIP) bypasses it.
- Rancher, in `3-cis-k3s-test-cluster`, is built but not applied.

---

## ROADMAP

### headlamp desktop access using wireguard to  the gcloud k3s clouster

### deploying custom fastapi app full lifecycle


#### Local Dev

- The fastapi app will be developed locally and use the two new gema and ollam llms through cloudflare.  
- adding second very small instance with docker to deploy to fastapi app
- keys will be stored in openboa which will be deployed in the k3s cluster but only accessible the new vm that will run the fastapi app running in a docker container
- create container in github using github actions add trivy scanning
 