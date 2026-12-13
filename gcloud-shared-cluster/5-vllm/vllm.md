# vLLM / Ollama Operator Guide

How to (re)apply, run, and verify the `llm` namespace stack - Ollama serving
a small Gemma model plus a CPU-only vLLM OpenAI-compatible endpoint - on the
shared control-plane node built by `3-cis-k3s-test-cluster`. Same tofu +
Ansible split as [4-cloudflare-admin-access](../4-cloudflare-admin-access/cloudflare-admin-access.md):
a tiny tofu stack just resolves the live VM and regenerates `inventory.ini`,
and an Ansible playbook does the actual work.

!!! note "Why no GitOps/ArgoCD here"
    ArgoCD's near-term focus in this cluster is shifting toward a future
    FastAPI demo app, not this stack. So this stage applies manifests
    directly via `kubectl apply` (see `ansible/roles/llm_install`) instead
    of going through an ArgoCD `Application` the way Prometheus/Grafana do
    (`argocd_prometheus_app`). Revisit only if a GitOps repo path for this
    stack shows up later.

## What gets deployed

| Component | Image                                                  | Notes                                                                                         |
| :-------- | :----------------------------------------------------- | :-------------------------------------------------------------------------------------------- |
| Ollama    | `ollama/ollama:latest`                                 | serves `gemma3:270m`, backed by a 5Gi `local-path` PVC                                        |
| vLLM      | `public.ecr.aws/q9t5s3a7/vllm-cpu-release-repo:v0.9.2` | OpenAI-compatible endpoint, serves `Qwen/Qwen2.5-0.5B-Instruct`, CPU-only (`--dtype=float32`) |

Both models are deliberately small - this node has no GPU, so inference is
CPU-only. Tunables (models, images, memory limits) live in
`ansible/group_vars/kube_cluster/vars.yml`.

## Rollout order (fresh apply, or after any change)

1. **Regenerate `inventory.ini`** from the live control-plane VM:
   ```bash
   cd 5-vllm
   source ./setenv-tofu.sh
   tofu init
   tofu apply
   ```
2. **Apply the LLM stack**:
   ```bash
   ansible-playbook -i inventory.ini ansible/vllm-install.yml
   ```
   This renders `llm-stack.yaml.j2` (namespace, PVC, Ollama Deployment/Service,
   a one-shot `ollama-pull-model` Job, and - when `vllm_enabled` - the vLLM
   Deployment/Service), applies it with `kubectl`, then waits on each
   rollout/Job in turn. The vLLM wait is generous (`timeout=1800s`) since the
   image pull plus model download is slow on a CPU-only node.

## Verifying it works

Since Cilium's kube-proxy replacement (`cilium_kube_proxy_replacement: true`)
makes ClusterIPs host-reachable, there's no need to port-forward from your
laptop - SSH to the control-plane node once and curl the ClusterIPs
directly from there.

=== "Pod/rollout status"

    ```bash
    ssh rocky@$(cd ../5-vllm && tofu output -raw public_ip)
    export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
    sudo kubectl -n llm get pods
    sudo kubectl -n llm get svc
    ```

    Example `get svc` output - the **CLUSTER-IP** column (not a node IP
    from `kubectl get nodes`) is what you curl against in the next two
    tabs:

    ```text
    NAME     TYPE        CLUSTER-IP     EXTERNAL-IP   PORT(S)     AGE
    ollama   ClusterIP   10.43.12.34    <none>        11434/TCP   10m
    vllm     ClusterIP   10.43.56.78    <none>        8000/TCP    10m
    ```

=== "Ollama API"

    Same SSH session, using the `ollama` Service's ClusterIP from the
    command above - **not** `localhost` (the ClusterIP is a separate
    virtual IP; Cilium's host-reachable-services only intercepts traffic
    to that actual IP, not loopback):

    ```bash
    export ollama_clusterip=$(sudo kubectl -n llm get svc ollama -o jsonpath='{.spec.clusterIP}')
    curl http://$ollama_clusterip:11434/api/tags   # lists pulled models, expect gemma3:270m
    ```

=== "vLLM OpenAI-compatible API"

    Same SSH session, using the `vllm` Service's ClusterIP:

    ```bash
    export vllm_clusterip=$(sudo kubectl -n llm get svc vllm -o jsonpath='{.spec.clusterIP}')
    curl http://$vllm_clusterip:8000/v1/models   # expect Qwen/Qwen2.5-0.5B-Instruct
    ```

    !!! note
        ClusterIPs can change if those Services are recreated - re-check
        with `sudo kubectl -n llm get svc` if a curl stops connecting.

## Troubleshooting

??? bug "`curl: (7) Failed to connect to localhost port ...`"
    `localhost` doesn't work for these endpoints - the ClusterIP is a
    separate virtual IP, not bound to loopback. Use the actual ClusterIP
    from `sudo kubectl -n llm get svc` instead (see "Verifying it works"
    above).

??? bug "`ollama-pull-model` Job never completes"
    The job polls `http://ollama:11434/` until Ollama is ready, then issues
    the model pull. If it hangs past a few minutes, check
    `kubectl -n llm logs job/ollama-pull-model` and confirm the `ollama`
    pod itself is `Running` and its readiness probe is passing.

??? bug "vLLM pod stuck pending / OOMKilled"
    `vllm` requests 2Gi / limits 7Gi of memory - on a loaded node this can
    be tight alongside Ollama, ArgoCD, Grafana, and Headlamp. Check
    `kubectl -n llm describe pod -l app=vllm` for scheduling or OOM events;
    lower `vllm_max_model_len` / `vllm_kvcache_gb` in
    `ansible/group_vars/kube_cluster/vars.yml` if needed, or disable vLLM
    entirely with `vllm_enabled: false` and keep Ollama only.

??? bug "PVC stuck Pending"
    `ollama-models` uses the `local-path` StorageClass, which is node-local
    and single-node only (fine here - this cluster has exactly one node).
    If it's ever Pending, confirm the `local-path-provisioner` is still
    running in `kube-system`.

## Known follow-ups (not yet done)

- [ ] No Cloudflare Tunnel/Gateway route for vLLM/Ollama yet - only
      reachable via SSH port-forward today. See
      [6-cloudflare-mcp-waf](../6-cloudflare-mcp-waf/cloudflare-mcp-waf.md)
      for the in-progress work to publish `ollama.cranoak.org` /
      `vllm.cranoak.org`, protected by a Bearer-key WAF rule instead of
      interactive Access (since these are API endpoints, not a browser UI).
- [ ] No GitOps/ArgoCD wiring (see note above) - deliberately deferred.
- [ ] CPU-only inference, no GPU - fine for these demo-sized models, not a
      production-scale setup.

!!! note "Reference material, not part of the rollout path"
    [5-vllm/2-k3s-cluster/](./2-k3s-cluster) is the old standalone
    tofu+ansible cluster build this stage's `ansible/roles/llm_install` was
    lifted from. It's kept for reference only - don't run `tofu apply` or
    `ansible-playbook` from inside it.
