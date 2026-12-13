# Cloudflare Admin Access - Architecture Overview

How `argocd-admin.cranoak.org`, `grafana-admin.cranoak.org`, and
`headlamp-admin.cranoak.org` are published: one Cloudflare Tunnel, one
free-tier wildcard DNS record, one Cilium Gateway, zero cloud load
balancers. For exact commands, troubleshooting, and the operational
runbook, see
[cloudflare-admin-access.md](./cloudflare-admin-access.md). This file is the
conceptual map of what was built and why.

## Goals this design meets

1. **No paid wildcard cert.** A second-level wildcard like
   `*.admin.cranoak.org` needs Cloudflare's $10/mo Advanced Certificate
   Manager. A first-level wildcard, `*.cranoak.org`, is covered by free
   Universal SSL - so hostnames are single-level and hyphenated
   (`argocd-admin.cranoak.org`, not `argocd.admin.cranoak.org`).
2. **Gateway API instead of classic Ingress**, at no extra cost - it's a
   CRD-based routing model already built into the Cilium Helm chart
   already running in this cluster.
3. **No cloud load balancer.** `cloudflared` runs as an in-cluster
   Deployment making only outbound connections to Cloudflare's edge; the
   Gateway's Service is `NodePort` (not `LoadBalancer` - see "Why NodePort,
   not LoadBalancer" below), so nothing ever waits on a GCP forwarding
   rule.
4. **Existing explicit DNS records stay untouched.** `labs.cranoak.org`,
   `www`, `web`, `tech` keep resolving to their own targets - DNS always
   matches an explicit record before falling back to a wildcard.

## End-to-end request flow

```mermaid
sequenceDiagram
    actor U as Browser
    participant CF as Cloudflare Edge
    participant Access as Cloudflare Access
    participant Tunnel as Cloudflare Tunnel
    participant CD as cloudflared (in-cluster)
    participant GW as Cilium Gateway (admin-gateway)
    participant App as argocd-server / monitoring-grafana / headlamp

    U->>CF: GET https://argocd-admin.cranoak.org/
    CF->>Access: evaluate Access policy for this hostname
    alt not yet authenticated
        Access-->>U: 302 -> team.cloudflareaccess.com login
        U->>Access: log in with an allowed email (one-time code)
        Access-->>U: Access JWT cookie, redirect back
    end
    U->>CF: GET (with Access cookie)
    CF->>Tunnel: deliver over the existing outbound QUIC/HTTP2 connection
    Tunnel->>CD: dispatch to the connector
    CD->>GW: plain HTTP :80, Host header preserved
    GW->>App: HTTPRoute matches Host -> correct backend Service
    App-->>U: response flows back through the same chain
```

Note the Gateway listener is plain HTTP, not HTTPS: Cloudflare's edge is
the only TLS termination point (Option A, "HTTP inside the cluster," from
the original design discussion) - no cert-manager or in-cluster wildcard
certificate is needed.

## Component ownership: Terraform vs Ansible

```mermaid
flowchart LR
    subgraph CF["Cloudflare account (OpenTofu - cloudflare_admin.tf)"]
        direction TB
        T1["Tunnel + remotely-managed<br/>ingress config (config_src=cloudflare)"]
        T2["Wildcard DNS record<br/>*.cranoak.org -> tunnel"]
        T3["Access policy (shared allow-list)<br/>+ 3 Access apps, one per hostname"]
        T4["host_vars/k3s-vm/*.yml<br/>(tunnel token + app map, gitignored)"]
    end

    subgraph K8s["k3s cluster (Ansible - cloudflare-admin-access.yml)"]
        direction TB
        A1["cilium_gateway_api role:<br/>gatewayAPI.enabled=true<br/>ingressController.enabled=false"]
        A2["GatewayClass + CiliumGatewayClassConfig<br/>(forces Service type: NodePort)"]
        A3["Gateway admin-gateway<br/>(HTTP :80, hostname *.cranoak.org)"]
        A4["3x HTTPRoute<br/>(httproute role)"]
        A5["cloudflared Deployment<br/>(cloudflared_admin_tunnel role)"]
    end

    T4 -. "tunnel token" .-> A5
    T4 -. "hostnames/services map" .-> A4
    A1 --> A2 --> A3 --> A4
    A3 --> A5
```

Terraform owns everything account-level (Cloudflare never sees inside the
cluster); Ansible owns everything inside the cluster. The only thing that
crosses the boundary is the generated `host_vars` files - a secret file
(tunnel token, `0600`, gitignored) and a non-secret companion file (the
app->service/namespace/port map), so Ansible never hand-duplicates
anything Terraform already knows.

## Why NodePort, not LoadBalancer

Cilium's Gateway API controller creates a `LoadBalancer`-type Service by
default. This bare GCE VM has no cloud-controller-manager to assign that
Service an external IP, so the Gateway's `Programmed` condition would
stay `False` (`AddressNotAssigned`) forever - and per goal #3 above, an
external IP was never wanted anyway: `cloudflared` only ever needs the
Service's `ClusterIP`, which every Service type still gets.

`Gateway.spec.infrastructure.parametersRef` (a per-Gateway override) is
**not** supported by this Cilium version, so the fix goes through a
dedicated `GatewayClass` instead of the Helm-managed default one:

```mermaid
flowchart TB
    G["Gateway admin-gateway<br/>gatewayClassName: admin-gateway-class"]
    GC["GatewayClass admin-gateway-class<br/>controllerName: io.cilium/gateway-controller"]
    GCC["CiliumGatewayClassConfig admin-gateway-config<br/>spec.service.type: NodePort"]
    SVC["Service cilium-gateway-admin-gateway<br/>type: NodePort (has a ClusterIP too)"]

    G -->|parametersRef| GC
    GC -->|parametersRef| GCC
    GCC -.configures.-> SVC
    G -.generates.-> SVC
```

## Access model

One shared `cloudflare_zero_trust_access_policy` (the admin email
allow-list, maintained in exactly one place) is attached to **three
separate** `cloudflare_zero_trust_access_application`s - one per exact
hostname, not one application with a partial-label wildcard domain like
`*-admin.cranoak.org`. Cloudflare Access's support for partial-label
wildcard matching is undocumented/unverified; exact hostnames guarantee
`labs`/`www`/`web`/`tech.cranoak.org` can never accidentally fall under
an Access policy meant only for the admin tools.

## What's deployed right now

| Hostname                     | Backend                 | Namespace     |
| ---------------------------- | ----------------------- | ------------- |
| `argocd-admin.cranoak.org`   | `argocd-server:80`      | `argocd`      |
| `grafana-admin.cranoak.org`  | `monitoring-grafana:80` | `monitoring`  |
| `headlamp-admin.cranoak.org` | `headlamp:80`           | `kube-system` |

See `cloudflare-admin-access.md` for current `tofu output` values, the
rollout order, verification commands, and every gotcha hit along the way
(Helm `--set` dot-escaping, Cilium Helm upgrades needing an explicit
rollout restart, stale VM IPs, etc.).

## Known follow-up

Grafana's `root_url` isn't yet set to
`https://grafana-admin.cranoak.org` - cosmetic only (affects links
Grafana generates internally), not reachability.
