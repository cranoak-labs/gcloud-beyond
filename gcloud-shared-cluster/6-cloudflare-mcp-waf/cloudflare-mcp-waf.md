# Cloudflare MCP/WAF - Public LLM Endpoints Operator Guide

How to (re)apply, run, and verify public routes for the `ollama`/`vllm`
Services built by [5-vllm](../5-vllm/vllm.md), reusing the single shared
Cloudflare Tunnel + Cilium Gateway already built by
[4-cloudflare-admin-access](../4-cloudflare-admin-access/cloudflare-admin-access.md) -
no new tunnel, no new DNS record, same tofu + Ansible split as the other
stages: tofu resolves the live VM/zone and writes `inventory.ini` plus an
Ansible host_vars file, Ansible applies the Kubernetes-side HTTPRoutes.
Design rationale/decisions live in
[cloudflare-waf-architecture-guide.md](./cloudflare-waf-architecture-guide.md) - this file is the
"just tell me the commands" runbook.


!!! note "Why WAF + Bearer key instead of Cloudflare Access"
    The admin UIs (argocd/grafana/headlamp-admin) use interactive
    Cloudflare Access - a browser email-login redirect. That doesn't work
    for API/tool clients (e.g. VS Code's model picker), which just send a
    plain `Authorization: Bearer <key>` header and can't follow a login
    redirect. So `ollama.cranoak.org`/`vllm.cranoak.org` are protected by a
    zone WAF custom rule instead - Cloudflare blocks any request to those
    hostnames unless the header matches.

!!! warning "Singleton zone entry point, split ruleset design"
    Cloudflare allows only one `kind = "zone"` ruleset per
    `phase = "http_request_firewall_custom"` per zone. `main_waf.tf` splits
    this into two resources per Cloudflare's own ruleset model:
    `cloudflare_ruleset.llm_api_key_guard` (`kind = "custom"`, holds the
    actual rule - freely creatable, not subject to the limit) and
    `cloudflare_ruleset.zone_custom_firewall_entrypoint` (`kind = "zone"`,
    the single entry point, containing only an `execute` rule that
    dispatches to the guard above). Any future WAF rule for this zone
    should be its own `kind = "custom"` ruleset plus one more `execute`
    rule appended to the entry point - never a second `kind = "zone"`
    ruleset (see
    [terraform-provider-cloudflare#5599](https://github.com/cloudflare/terraform-provider-cloudflare/issues/5599)).
    If this zone already has a `kind = "zone"` entry point from elsewhere,
    `tofu apply` will conflict - import it instead (`tofu import
    cloudflare_ruleset.zone_custom_firewall_entrypoint
    <zone_id>/<ruleset_id>`) and add the execute rule to its existing
    `rules` list.

!!! danger "The key is not actually secret - this is a deterrent, not Access"
    `var.llm_api_key` is interpolated directly into the rule `expression`,
    so it's stored in plaintext in the OpenTofu state and readable by
    anyone with `Zone WAF: Read` on the token/account. This is fine as a
    lightweight deterrent against anonymous public traffic, but it is
    **not** equivalent to Cloudflare Access - don't treat it as a real
    secret boundary. Only Access Service Tokens actually fix this.

## What this adds

| Hostname               | Backend Service (namespace `llm`) | Port  | Auth                          |
| :---------------------- | :--------------------------------- | :---- | :----------------------------- |
| `ollama.cranoak.org`    | `ollama`                           | 11434 | WAF rule - `Authorization: Bearer <llm_api_key>` |
| `vllm.cranoak.org`      | `vllm`                             | 8000  | WAF rule - `Authorization: Bearer <llm_api_key>` |

No new `cloudflare_zero_trust_tunnel_cloudflared` and no new DNS record -
the existing `*.cranoak.org` wildcard already routes everything through
the same `admin-gateway` Cilium Gateway; this stage only adds two
HTTPRoutes plus the WAF rule guarding them.

## One-time setup: credentials

1. **Extend the Cloudflare API token's permissions** - the token already
   used for `4-cloudflare-admin-access` (exported as
   `TF_VAR_cloudflare_api_token`) needs one more permission added in the
   dashboard to manage the `cloudflare_ruleset` resource in `main_waf.tf`:
   - `Zone > WAF > Edit` (API permission name `Zone WAF Write`), scoped to
     the `cranoak.org` zone.

   Editing an existing token's permissions keeps the same secret value -
   no re-export needed.

2. **Generate the key once, then add it** to the same file
   `4-cloudflare-admin-access` already uses, `~/.cloudflared/gcloud-tunnels.sh`.
   This is a **separate secret you generate yourself** - Cloudflare
   doesn't issue it, and it must **not** be the Cloudflare API token
   (that's a live account credential; this is just a shared Bearer value
   your clients send):

   ```bash
   openssl rand -hex 32
   ```

   64 hex characters - passes `variables_waf.tf`'s validation regex
   (16+ URL-safe characters) with no quoting/escaping issues in the rule
   expression. Add the result as a new line in
   `~/.cloudflared/gcloud-tunnels.sh`:

   ```bash
   export TF_VAR_llm_api_key="<paste the generated value here>"
   ```

   !!! warning "Generate once - don't re-run this every session"
       Re-exporting a fresh value each shell session changes the WAF
       rule on every `tofu apply`, and every client that already has the
       old key starts getting 403s. Generate it once, store it in
       `~/.cloudflared/gcloud-tunnels.sh`, and only rotate deliberately
       (updating every client's `Authorization` header and/or vLLM's
       `--api-key` flag at the same time, if you ever enforce it there
       too).

   `TF_VAR_cloudflare_api_token` is already exported in that same file -
   this stage reuses it (same token, now with the added `Zone WAF Write`
   permission) purely to authenticate the `cloudflare` provider; it's
   never used as the Bearer value itself.

## Rollout order (fresh apply, or after any change)

1. **Regenerate `inventory.ini` and the WAF rule / HTTPRoute host_vars**:
   ```bash
   cd 6-cloudflare-mcp-waf
   source ./setenv-tofu.sh
   source ~/.cloudflared/gcloud-tunnels.sh
   tofu init
   tofu apply
   ```
   `var.llm_waf_action` defaults to `"log"` - the first apply only logs
   unauthorized requests in Cloudflare's Security Events, it does **not**
   block them yet.
2. **Apply the HTTPRoutes**:
   ```bash
   ansible-playbook -i inventory.ini ansible/llm-httproutes.yml
   ```
3. **Confirm logging looks right, then flip to blocking**: hit both
   hostnames with and without the key (see "Verifying it works" below),
   check Security Events for the matching log entries, then:
   ```bash
   export TF_VAR_llm_waf_action=block
   tofu apply
   ```

## Verifying it works

=== "From outside (the actual test)"

    ```bash
    # missing/incorrect key - expect 403 with the JSON error body once
    # TF_VAR_llm_waf_action=block has been applied (while still "log",
    # this will return 200 and only show up in Security Events)
    curl -s -o /dev/null -w '%{http_code}\n' https://ollama.cranoak.org/api/tags

    # correct key - expect 200 either way
    curl -s -H "Authorization: Bearer $TF_VAR_llm_api_key" https://ollama.cranoak.org/api/tags
    curl -s -H "Authorization: Bearer $TF_VAR_llm_api_key" https://vllm.cranoak.org/v1/models
    ```

=== "HTTPRoute applied"

    ```bash
    ssh rocky@$(tofu output -raw public_ip)
    export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
    sudo kubectl -n llm get httproute
    ```

## Troubleshooting

??? bug "403 Forbidden on `tofu apply` (creating the ruleset)"
    The API token lacks the `Zone > WAF > Edit` permission (see "One-time
    setup" above). Edit the token in the dashboard - editing an existing
    token's permissions keeps the same secret value, no re-export needed.

??? bug "`curl` to the public hostname hangs or 404s"
    Confirm the HTTPRoute actually applied (`sudo kubectl -n llm get
    httproute`) and that `5-vllm`'s `ollama`/`vllm` Services and pods are
    `Running` first - this stage only adds routing in front of them, not
    the pods themselves (see [vllm.md](../5-vllm/vllm.md)).

??? bug "Requests without a key aren't blocked (still get 200)"
    Expected while `var.llm_waf_action` is still `"log"` (the default) -
    see "Rollout order" above. Set `TF_VAR_llm_waf_action=block` and
    `tofu apply` once you've confirmed the matches in Security Events.

??? bug "WAF rule always returns 403, even with the right key"
    Check that `TF_VAR_llm_api_key` in your shell matches what's actually
    applied - `tofu apply` only updates the rule when the variable value
    changes at plan time. Re-run `tofu plan` after exporting it to confirm
    there's no pending diff.

??? bug "`tofu apply` conflicts on `zone_custom_firewall_entrypoint`"
    This zone already has a `kind = "zone"`, `http_request_firewall_custom`
    ruleset from somewhere else - Cloudflare only allows one. Import the
    existing one (`tofu import
    cloudflare_ruleset.zone_custom_firewall_entrypoint
    <zone_id>/<ruleset_id>`) and merge its `rules` list with the
    `execute_llm_api_key_guard` rule instead of letting Terraform create a
    new one.

??? bug "Adding a future WAF rule breaks `tofu apply` with a Cloudflare API conflict"
    Almost certainly a second `kind = "zone"` ruleset targeting the same
    `zone_id` + `phase = "http_request_firewall_custom"`. Add a new
    `kind = "custom"` ruleset for the new rule, then append one more
    `execute` rule to `zone_custom_firewall_entrypoint`'s `rules` list -
    don't create a second `kind = "zone"` resource.

## Known follow-ups (not yet done)

- [ ] This closes the first "Known follow-up" from
      [vllm.md](../5-vllm/vllm.md) (external exposure) - update that doc's
      checklist once this is applied and verified.
- [ ] The broader MCP tooling idea this came from (Kubernetes/Grafana/Trivy
      MCP servers behind a Cloudflare Zero Trust MCP Server Portal) is
      **not** built here - this stage only covers routing the two LLM
      endpoints that already exist. Revisit as a separate stage if that's
      still wanted.
- [ ] No rate limiting beyond the Bearer-key check - fine for a demo/single
      operator, not hardened for arbitrary public traffic.
- [ ] The Bearer key is only checked at Cloudflare's edge (the WAF rule),
      not at Ollama/vLLM itself - anyone with direct cluster access (e.g.
      the SSH + ClusterIP curl steps in [vllm.md](../5-vllm/vllm.md)'s own
      "Verifying it works") bypasses it entirely. vLLM supports a
      `--api-key` flag for origin-level enforcement if that gap ever
      matters; Ollama has no equivalent native option.