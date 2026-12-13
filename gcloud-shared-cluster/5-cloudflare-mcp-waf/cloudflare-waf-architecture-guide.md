# Cloudflare WAF for LLM Endpoints - Architecture & Implementation Guide

How `ollama.cranoak.org` and `vllm.cranoak.org` are published and
protected: zero new Cloudflare Tunnels, zero new DNS records, one
Bearer-key WAF rule instead of a browser login. For exact commands,
verification steps, and every gotcha hit along the way, see
[cloudflare-mcp-waf.md](./cloudflare-mcp-waf.md) - this file is the
conceptual map of what was built, why, and what was deliberately left out.

## Origin and scope

This stage started from an AI-generated plan (kept, lightly trimmed, in
[add-vllm-to-cloudflare-tunnel.md](./add-vllm-to-cloudflare-tunnel.md)) to
emulate Rancher AI ("Liz") by exposing `llama`/`gemma`-style endpoints to
VS Code's model picker *and* standing up a Kubernetes/Grafana/Trivy MCP
server portal (`mcp.cranok.org`) for cluster ops. Two things changed on
the way to what's actually built:

- The domain in that plan, `cranok.org`, was a typo for the zone this
  cluster actually uses, `cranoak.org` - fixed everywhere in the real
  implementation.
- Scope was cut down to **just** routing the two already-running LLM
  endpoints ([5-vllm](../5-vllm/vllm.md)'s `ollama` and `vllm` Services).
  The MCP server portal idea (new `k8s-mcp`/`grafana-mcp`/`trivy-mcp` pods
  plus a Cloudflare Zero Trust MCP Portal) is **not** built here - see
  "Known follow-up" below.

## Goals this design meets

1. **Reuse the existing Tunnel/Gateway, add nothing new at the Cloudflare
   account level except the two hostnames and the WAF rule.** The
   `*.cranoak.org` wildcard built by
   [4-cloudflare-admin-access](../4-cloudflare-admin-access/cloudflare-archtecture.md)
   already routes every hostname to the same `admin-gateway` Cilium
   Gateway - this stage only adds two HTTPRoutes there.
2. **No interactive login for API/tool clients.** The admin UIs
   (argocd/grafana/headlamp-admin) use a Cloudflare Access browser
   redirect, which a plain HTTP client (VS Code's model picker, `curl`)
   can't follow. A WAF rule checking `Authorization: Bearer <key>`
   works for both.
3. **Safe rollout, not instant-block.** A brand-new WAF rule can lock out
   legitimate traffic if the expression has a typo. The rule's `action` is
   a variable defaulting to `"log"` - only flips to `"block"` once you've
   confirmed the matches in Cloudflare's Security Events.
4. **No illusion of real secrecy.** The Bearer key is a deterrent against
   anonymous public traffic, not an access-control boundary - it's
   interpolated into the rule expression and thus sits in OpenTofu state
   in plaintext. This is called out explicitly rather than presented as
   equivalent to Access.

## End-to-end request flow

```mermaid
sequenceDiagram
    actor C as VS Code / curl
    participant CF as Cloudflare Edge
    participant WAF as WAF ruleset (llm_api_key_guard)
    participant Tunnel as Cloudflare Tunnel
    participant CD as cloudflared (in-cluster)
    participant GW as Cilium Gateway (admin-gateway)
    participant App as ollama / vllm Service

    C->>CF: GET https://ollama.cranoak.org/api/tags
    CF->>WAF: evaluate http_request_firewall_custom
    alt missing/incorrect Authorization: Bearer <key>
        WAF-->>C: action=log -> request still proceeds (first rollout)<br/>action=block -> 403 JSON error, stops here
    end
    CF->>Tunnel: deliver over the existing outbound connection
    Tunnel->>CD: dispatch to the connector
    CD->>GW: plain HTTP :80, Host header preserved
    GW->>App: HTTPRoute matches Host -> ollama/vllm Service
    App-->>C: response flows back through the same chain
```

## Component ownership: Terraform vs Ansible

```mermaid
flowchart LR
    subgraph CF["Cloudflare account (OpenTofu - main_waf.tf)"]
        direction TB
        T1["cloudflare_ruleset.llm_api_key_guard<br/>(kind=custom, holds the rule)"]
        T2["cloudflare_ruleset.zone_custom_firewall_entrypoint<br/>(kind=zone, singleton, execute-only)"]
        T3["ansible/host_vars/k3s-vm/llm-apps.yml<br/>(gateway name/ns + hostname/service map)"]
    end

    subgraph K8s["k3s cluster (Ansible - llm-httproutes.yml)"]
        direction TB
        A1["httproute role (reused as-is<br/>from 4-cloudflare-admin-access)"]
        A2["HTTPRoute ollama-route<br/>-> ollama.llm:11434"]
        A3["HTTPRoute vllm-route<br/>-> vllm.llm:8000"]
    end

    T2 -->|execute| T1
    T3 -. "hostnames/services map" .-> A1
    A1 --> A2
    A1 --> A3
```

Terraform owns the Cloudflare-account-level WAF rule; Ansible owns the
in-cluster HTTPRoutes, reusing the **same** `admin-gateway` Gateway that
4-cloudflare-admin-access created - this stage never touches the Gateway
or the Tunnel itself.

## Why a split ruleset

Cloudflare allows only **one** `kind = "zone"` ruleset per
`phase = "http_request_firewall_custom"` per zone - confirmed both by
Cloudflare's own Terraform docs and
[terraform-provider-cloudflare#5599](https://github.com/cloudflare/terraform-provider-cloudflare/issues/5599).
A single ruleset holding every rule directly would mean any unrelated
future stage needing a WAF rule has to edit *this* stage's resource.
Instead:

- `llm_api_key_guard` (`kind = "custom"`) holds the actual rule - any
  number of these can exist, each independently owned by whichever stage
  created it.
- `zone_custom_firewall_entrypoint` (`kind = "zone"`) is the one
  mandatory entry point for the zone, and only ever contains `execute`
  rules dispatching to `custom`-kind rulesets like the one above.

A future stage adding its own WAF rule creates its own `custom` ruleset
and appends one more `execute` rule to the entry point - it never touches
`llm_api_key_guard`'s rules, and there's still only one `zone`-kind
ruleset for the whole zone.

## Access model

Unlike the admin UIs' shared `cloudflare_zero_trust_access_policy` +
per-hostname `cloudflare_zero_trust_access_application`, `ollama` and
`vllm` have **no** Cloudflare Access application at all - they're reachable
by anyone who can reach `*.cranoak.org` and send the right header. The WAF
rule is the only gate. See `cloudflare-mcp-waf.md`'s `!!! danger`
admonition for why this isn't a real secret boundary, and consider Access
Service Tokens instead if that ever matters more than it does for a
demo/single-operator setup.

### State encryption and compliance

`var.llm_api_key` sits in plaintext in the OpenTofu state object (see
above), and OpenTofu's own state encryption is not enabled on this
backend (see "One-time setup" in `cloudflare-mcp-waf.md` - no
`terraform { encryption { ... } }` block is configured on any `backend
"gcs"` in this repo). For a workload under full regulatory compliance
(e.g. HIPAA/Medicare-type data-handling requirements), state holding a
live credential like this would need to be encrypted at rest beyond
GCS's own default object encryption.

That's deliberately **not** done here: this is a test/demo cluster, not a
regulated workload, and the compensating controls already in place
(Google Cloud IAM restricting who can read objects in the
`cranoak-org-tofu-state` bucket, and Cloudflare's own account/token
permission model restricting who can read the live WAF rule) are judged
sufficient for this cluster's actual risk level. Revisit with OpenTofu
state encryption (a key provider + the `encryption` block) if this ever
needs to meet an actual compliance requirement.

## What's deployed right now

| Hostname             | Backend Service (namespace `llm`) | Port  | Auth                                        |
| :------------------- | :-------------------------------- | :---- | :------------------------------------------ |
| `ollama.cranoak.org` | `ollama`                          | 11434 | WAF - `Authorization: Bearer <llm_api_key>` |
| `vllm.cranoak.org`   | `vllm`                            | 8000  | WAF - `Authorization: Bearer <llm_api_key>` |

See `cloudflare-mcp-waf.md` for current `tofu output` values, the rollout
order (including the log-before-block step), verification commands, and
every gotcha hit along the way.

## Known follow-up

The MCP server portal idea this grew out of - `kubernetes-mcp-server`,
`grafana/mcp-grafana`, and a Trivy MCP server deployed in-cluster,
aggregated behind a Cloudflare Zero Trust MCP Server Portal
(`mcp.cranoak.org`) and wired into VS Code's `.vscode/mcp.json` - is
**not** built. If revisited, it's a separate stage: new pods, new
RBAC/ServiceAccounts, and Cloudflare's actual MCP Portal feature (which
uses Access Service Tokens, not a WAF header rule like this one).

## Rate limiting (considered, not added)

Evaluated adding a rate limit alongside the API key guard; decided
against it for now - notes kept here in case it's revisited.

Cloudflare's Free tier does include rate limiting, but with real
constraints (per the
[availability matrix](https://developers.cloudflare.com/waf/rate-limiting-rules/#availability)):

- **One rule per zone** - if `cranoak.org` ever gets a rate limiting rule
  from elsewhere, it would have to be removed to add this one.
- **IP-only characteristic**, **10-second period**, **10-second
  mitigation timeout**, **`block` action only** - no finer-grained control
  on Free.
- **No custom response** - custom responses for rate-limited requests are
  Pro and above, so a Free-tier block would show Cloudflare's default
  block page, not a JSON body matching the API key guard's.
- **`requests_to_origin` isn't available** - rate limiting counts cached
  assets too, which doesn't matter here since these hostnames go through
  the Tunnel, not Cloudflare's cache.
- **`cf.colo.id` must be listed explicitly** in `characteristics` when
  creating via the API/Terraform, alongside `ip.src`.

**Decision**: skip it. The Bearer-key guard is the part that actually
demonstrates something for this use case; a rate limit adds a Free-tier
plan constraint and a second ruleset (`phase = "http_ratelimit"`, plus its
own `execute` rule on that phase's entry point - same split pattern as
`llm_api_key_guard`) for little value on a demo/single-operator setup.
Reference shape if this changes later:

```hcl
resource "cloudflare_ruleset" "llm_rate_limit" {
  zone_id     = local.cloudflare_admin.cloudflare_zone_id
  name        = "${var.cluster_name}-llm-ratelimit"
  description = "Free-tier rate limit for public LLM endpoints"
  kind        = "custom"
  phase       = "http_ratelimit"

  rules = [{
    ref         = "rate_limit_llm_endpoints"
    description = "Limit LLM API requests per IP"
    enabled     = true
    action      = "block"
    expression  = "(http.host in {${join(" ", [for a in local.llm_apps : "\"${a.hostname}\""])}})"
    ratelimit = {
      characteristics     = ["cf.colo.id", "ip.src"]  # Free: IP only
      period              = 10                        # Free: 10s only
      requests_per_period = 30
      mitigation_timeout  = 10                        # Free: 10s only
    }
  }]
}
```

(Plus an `execute` rule for it on the `http_ratelimit` entry point - same
pattern as the guard.)
