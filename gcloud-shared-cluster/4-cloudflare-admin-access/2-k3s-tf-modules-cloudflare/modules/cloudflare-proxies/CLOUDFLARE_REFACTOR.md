# Cloudflare Access Proposal

![Cloudflared](./cloudflard.png)

## Overall goal

Use the existing Cloudflare zone `cranoaklabs.org` for Kubernetes API access and two web applications,
without provisioning an OCI or other cloud load balancer:

>NOTE: R2 storage needs activated to use remote tofu/terraform state

1. `k8admin.cranoaklabs.org`: Kubernetes Headlamp administration UI.
2. `app1.cranoaklabs.org`: nginx static site initially; possibly Hubble later.

The existing `k3s.cranoaklabs.org` route is a separate TCP route to the
Kubernetes API, not a Headlamp HTTP route.

This document proposes options and an implementation sequence. It does not
create DNS records, Access policies, tunnels, or Kubernetes resources.
Headlamp's existing Helm installation and SSH access remain the starting point;
see [the cluster administration guide](../k3s-cluster-headlamp/CLUSTER_ADMIN_GUIDE.md).

## Kubernetes API client options: k3s.cranoaklabs.org

The current [Cloudflare Terraform configuration](./cloudflare.tf) defines the
tunnel, TCP ingress to `127.0.0.1:6443` on the control plane, connector token
lookup, DNS record, and email-based Access policy/application. The connector
token lookup is a data source, not an Access service token. The tunnel and
its Ansible-driven `cloudflared` install are fully automated; there is no
separate manual/interactive setup guide to follow anymore (see this state's
[README.md](./README.md)).

These API options are distinct from the Headlamp options below; **API Option B**
means service-token authentication, whereas **Headlamp Option B** means human
authentication through an MFA-capable identity provider.

| API option | Client authentication | Intended use | Additional configuration |
| --- | --- | --- | --- |
| **A. Interactive browser authentication** | `cloudflared access tcp` obtains a human Access session through browser login. | Administrator workstation; prefer an MFA-capable IdP for routine human administration. | Existing email Allow policy; enable One-time PIN if using email codes. |
| **B. Non-interactive Access service token (preferred for automation)** | `cloudflared access tcp` presents a Client ID and Client Secret without browser login. | Dedicated CI runner or unattended client. | Service token and a Service Auth policy attached to the API Access application. |

**Decision:** Prefer API Option B for unattended access, provided the controls
below are implemented and verified. It is not inherently more secure than
interactive MFA: possession of the service token is sufficient to pass its
Access policy. Retain Option A or SSH for human administration and recovery.
Neither option replaces Kubernetes authentication, certificate validation, or
RBAC.

### API Option A: interactive access

Run on the workstation and keep the process in the foreground:

```bash
cloudflared access tcp \
  --hostname k3s.cranoaklabs.org \
  --url 127.0.0.1:6446
```

Complete Access browser authentication. In a second local terminal:

```bash
export KUBECONFIG="$HOME/.kube/oci-k3s-config"
kubectl config use-context oci-cloudflare
kubectl get nodes -o wide
```

### API Option B: service-token design and client

Proposed Terraform changes, not implemented by this document:

1. Create an account-scoped `cloudflare_zero_trust_access_service_token` for
   each independent automation identity, with an explicitly approved expiration.
2. Create an account-scoped `cloudflare_zero_trust_access_policy` with
   `decision = "non_identity"` (the dashboard's **Service Auth** action), selecting
   only that token via `include[].service_token.token_id`. Do not use a Bypass
   policy or an all-service-tokens selector.
3. Attach the policy to the `k3s_api` Access application's `policies` list.
   Retain the existing human Allow policy only if interactive access is intended.
4. Prefer `account_id = var.cloudflare_account_id` for the Access application
   to match the policy scope; do not set both `account_id` and `zone_id`.
   The API supports either endpoint scope; `zone_id` is not merely a domain
   lookup. Review any scope migration in the plan before applying. The DNS
   record remains zone-scoped.
5. Verify the installed provider schema and reviewed plan before applying.
   The provisioning API token needs the relevant service-token management
   permission (Access: Service Tokens Write/Edit); this is separate from
   Access: Apps and Policies Write/Edit.

Deliver the Access Client ID and Client Secret from an approved secret manager
or masked CI secrets as `TUNNEL_SERVICE_TOKEN_ID` and
`TUNNEL_SERVICE_TOKEN_SECRET`. Do not paste secrets into commands or commit them
to environment files. With those environment variables already set:

```bash
: "${TUNNEL_SERVICE_TOKEN_ID:?Load the Access Client ID from the secret store}"
: "${TUNNEL_SERVICE_TOKEN_SECRET:?Load the Access Client Secret from the secret store}"
cloudflared access tcp \
  --hostname k3s.cranoaklabs.org \
  --url 127.0.0.1:6446
```

These are `cloudflared`'s supported service-token environment variables; verify
them with `cloudflared access tcp --help` for the installed version. The
corresponding flags are `--service-token-id` and `--service-token-secret`, not
`--cf-access-client-id` and `--cf-access-client-secret`. Environment injection
avoids command-line exposure, but is not a security boundary against other
processes running as the same user or an administrator.

Use the same `oci-cloudflare` kubeconfig context as Option A:
`server: https://127.0.0.1:6446`, original CA data, and a verified API certificate
name (`tls-server-name: controlplane-01` for the current cluster). Local SSH
uses port `6443`; do not put both listeners on that port. In CI, supervise the
client, wait for listener readiness, run the required Kubernetes operation,
and terminate that specific client process when the job ends.

### Security requirements and acceptance tests for API Option B

- Bind the listener to loopback only, and use an isolated runner/user. Any
  local process that can connect to it can use the established Access path,
  although Kubernetes credentials are still required.
- Give the automation its own Kubernetes identity with narrowly scoped RBAC,
  preferably short-lived credentials. Do not reuse the k3s administrator
  kubeconfig or Headlamp's `cluster-admin` token for routine automation.
- Keep the Terraform API token, control-plane tunnel connector token, Access
  service token, and Kubernetes credentials separate. Protect Terraform state
  and plans: marking outputs `sensitive` does not remove secrets from state.
- Set token expiration, monitor expiry, rotate before expiry, and test
  revocation. Limit token distribution and audit Access and Kubernetes activity.
- Restrict the service-token policy to `k3s.cranoaklabs.org`. Do not attach it
  to the Headlamp browser application merely to avoid human MFA.
- Keep the API private at the origin; do not add a public inbound `6443` rule
  to make the tunnel work. Retain API TLS verification; never use
  `insecure-skip-tls-verify`.

| API test | Required result |
| --- | --- |
| Valid service token in a fresh client without cached human login | Required Kubernetes operation succeeds without a browser, using valid Kubernetes credentials. |
| Missing, wrong, expired, or revoked service token without cached human login | New Access connection is denied; an interactive login prompt must not count as automation success. |
| Valid Access token but missing or invalid Kubernetes credentials | Kubernetes rejects the operation. |
| Valid restricted Kubernetes identity attempts an unauthorized operation | Kubernetes RBAC denies the operation. |
| Service-token revocation | New connections fail; also test existing sessions and document their termination behavior rather than assuming immediate disconnection. |
| Tunnel recreated after deletion | DNS targets the new tunnel and the control-plane connector uses its new token; restarting with the deleted tunnel's token is insufficient. |
| Recovery | Interactive Access or SSH remains usable by the approved administrator. |

## Step 6: Add k8admin.cranoaklabs.org

### Constraints and existing access

- Headlamp is installed as Helm release `headlamp` in `kube-system`, with
  private service `headlamp` on port `80`.
- Cilium supplies cluster networking. Installing a web gateway is a separate
  decision from using Cilium as the CNI.
- Retain the SSH API tunnel and local Headlamp port-forward as recovery access.
  Headlamp uses local port `8081`; Zensical documentation reserves `8080`.
- Do not publish Kubernetes API port `6443`, kubectl proxy port `8888`, or the
  local Headlamp port-forward as the Headlamp HTTP origin. The separately
  protected API TCP route above is not a Headlamp route.
- Prefer no new inbound Internet ports on the OCI node. Public DNS alone does
  not enforce authentication.

### Options

| Option                                                                      | Request path and restriction                                                          | Cloud load balancer?                            | Trade-offs                                                                                                                                                                                      |
| --------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- | ----------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **A. Cloudflare Tunnel + Access email PIN (recommended first)**       | Browser -> Cloudflare Access -> outbound `cloudflared` tunnel -> Headlamp ClusterIP | No                                              | Simple browser access; no public origin listener or ingress controller. Email allowlist gates entry, but Kubernetes login is still required.                                                    |
| **B. Tunnel + Access with an MFA-capable identity provider**          | Same network path as A; authenticate with an IdP and enforce MFA                      | No                                              | Stronger administrator authentication than email-only PIN; requires IdP setup. Device posture requirements can be added where supported by the account and client setup.                        |
| **C. Private tunnel routing + enrolled Cloudflare One Client (WARP)** | Enrolled administrator device -> Cloudflare private network -> private Headlamp route | No                                              | Removes ordinary public-browser reachability; needs client enrollment, private DNS/routing, and explicit identity/network policy. Not a drop-in replacement for the public-hostname route in A. |
| **D. Tunnel + internal Cilium Ingress/Gateway + Access**              | Browser -> Access -> tunnel -> internal Cilium/Envoy gateway -> Headlamp              | No, if explicitly configured without a cloud LB | Useful for centralized routing or Cilium ingress learning; adds configuration and policy complexity for only two services. Ensure the tunnel can reach the chosen internal listener.            |
| **E. Public Cilium ingress on the node**                              | Browser -> Cloudflare proxy + Access -> node listener -> Cilium/Envoy -> Headlamp     | No, with explicit NodePort or host-network mode | Requires inbound origin connectivity, TLS, firewall restrictions, and origin-side Access JWT validation to prevent direct-origin bypass. More exposed and harder to operate than A.             |

**Recommendation:** Start with A, keeping the origin private. Prefer B for
longer-term administrator access. Choose D only when learning or centralizing
Cilium HTTP routing is an explicit goal; neither an ingress controller nor
Cluster Mesh is necessary to publish Headlamp through a tunnel.

### Recommended architecture

```text
Administrator browser
  |
  | HTTPS: k8admin.cranoaklabs.org
  v
Cloudflare edge + Access
  | Exact approved email addresses; email PIN or MFA-capable IdP
  | Access application covers the entire hostname, not only /login
  v
Cloudflare Tunnel (connections initiated outbound by cloudflared)
  v
cloudflared Deployment in a dedicated namespace
  | Validate the Access JWT for the application
  | Cilium policy restricts permitted origin traffic
  v
http://headlamp.kube-system.svc.cluster.local:80
  v
Headlamp login -> Kubernetes authentication and RBAC
```

The tunnel targets the in-cluster service, **not** `localhost:8081` on the
workstation. Local ports `8080`, `8081`, and `8888` are unrelated to the public
route. Headlamp is served at `/`, so this proposal does not require the
service-proxy `config.baseURL` workaround.

Cloudflare terminates browser TLS, and the tunnel encrypts the connection to
`cloudflared`. The proposed final pod-to-service hop is HTTP inside the cluster;
do not describe it as end-to-end TLS. If that hop must also be encrypted, plan
validated origin HTTPS or a separately tested supported encryption configuration.

### Email-PIN restriction

1. In Cloudflare Zero Trust, explicitly enable the **One-time PIN** identity
   provider if it is not already configured.
2. Create a self-hosted Access application covering the entire hostname
   `k8admin.cranoaklabs.org`, including assets and API paths.
3. Add an **Allow** policy listing only the administrator's approved, exact
   email addresses. Do not use `Everyone`, an entire email domain, or a
   `Bypass` policy for this admin UI.
4. Select One-time PIN as the application's login method. Start with a short
   application session, such as one hour; verify available settings in the account.
5. Leave unmatched users denied. Cloudflare only sends a PIN to an allowed
   address; the displayed "code sent" message alone does not prove authorization.
6. Protect the mailbox with MFA. Email PIN proves access to that mailbox; it is
   not by itself phishing-resistant MFA. Prefer option B when stronger
   administrator authentication is required.

**Two separate authorization layers:** Passing Cloudflare Access does not
automatically log a user into Kubernetes or map an email address to Kubernetes
RBAC. Keep Headlamp token login initially. The current chart's `headlamp`
service account has `cluster-admin`; do not give its token to every allowed
email user. Prefer separate short-lived identities with narrowly scoped RBAC
for ordinary viewing, and reserve administrator credentials for administration.
Single sign-on to Headlamp would be a separate OIDC/RBAC design and validation
task, not a property of enabling Access.

### Tunnel and origin controls

- Create a named, remotely managed Cloudflare Tunnel and run a pinned,
  ARM64-compatible `cloudflared` image in a dedicated namespace. A single
  connector is sufficient for initial testing. Two replicas can improve
  connector availability but do not provide node HA on this single-node cluster.
- Store the tunnel token in a Kubernetes Secret using an approved secret
  delivery method. Do not commit tokens, rendered Secrets, or credentials in
  values files. Give the connector no Kubernetes RBAC permissions and disable
  automatic service-account-token mounting unless a verified feature needs it.
- Configure only the intended published hostname:
  `k8admin.cranoaklabs.org` -> `http://headlamp.kube-system.svc.cluster.local:80`.
  Do not configure wildcard routes to arbitrary services; leave unmatched
  hostnames unrouted (an explicit final `http_status:404` rule for a
  locally managed configuration).
- Configure **Protect with Access** on the tunnel route so `cloudflared`
  validates the correct Access application audience and team before forwarding.
  For a locally managed tunnel, the corresponding settings are
  `originRequest.access.required`, `teamName`, and `audTag`. Verify that missing
  or wrong-audience JWTs are rejected.
- Create the exact proxied DNS route to the tunnel, normally a CNAME to
  `<TUNNEL-UUID>.cfargotunnel.com`, not an A record exposing the OCI node.
  Check for an existing conflicting record before changing DNS.
- No OCI ingress rule is needed for the tunnel. Permit the connector's required
  outbound traffic: Cloudflare Tunnel uses port `7844` (UDP for QUIC or TCP for
  HTTP/2), with DNS and any additional documented dependencies permitted as
  needed. Do not assume allowing only outbound HTTPS `443` is enough.
- Keep Headlamp as `ClusterIP` with Helm ingress disabled for option A.
  Explicitly bypass caching for the admin hostname; never add a Cache Everything
  rule for authenticated dashboard content.

### Where Cilium fits

**Cilium network policy:** Add narrowly targeted policy, not a blanket
default-deny for `kube-system`. Restrict Headlamp ingress to the connector
namespace/pod identity and its actual pod port. Service port `80` may map to a
different target port; inspect the installed Service before writing policy.
Restrict connector egress to Headlamp, DNS, and documented tunnel dependencies.
Preserve Headlamp's required Kubernetes API access and verify DNS, readiness
probes, and recovery access after enforcement. These are policy requirements,
not a ready-to-apply manifest.

**Cilium Service Mesh / Ingress / Gateway API:** Supplies HTTP routing and
policy capabilities but does not, by itself, implement Cloudflare's email-PIN
identity flow. Standard Cilium Ingress creates a `LoadBalancer` Service by
default. For option D or E, explicitly select a supported non-cloud-LB exposure
mode and test it against the installed Cilium version. Do not enable the
default ingress configuration and assume it meets the no-load-balancer goal.

**Cilium Cluster Mesh:** Connects multiple Kubernetes clusters for cross-cluster
networking and service discovery. It is not required for this single cluster
and is not an email authentication mechanism. Defer it unless a multi-cluster
requirement emerges.

### Proposed implementation order

1. Confirm the intended cluster context and existing Headlamp Service,
   deployment, service account, and RBAC. Record current Helm values.
2. Select A or B and approve exact allowed identities and session duration.
   Check the account's current Cloudflare Access entitlements and limits.
3. Create and verify the Access application/policy **before publishing DNS**.
4. Create the tunnel, deliver its credential securely, and deploy `cloudflared`.
   Verify connector health and connectivity to the private Headlamp service.
5. Configure the hostname's origin route and origin-side Access JWT validation,
   then publish the DNS route. No public origin listener is introduced.
6. Add and test targeted Cilium restrictions without disrupting the cluster.
7. Complete the acceptance tests below before treating the hostname as ready.
8. Automate the proven configuration with the repository's OpenTofu/Kubernetes
   workflows, pinning provider/chart/image versions and keeping secrets out of Git.

Do not copy a Cloudflare provider resource example into this module until the
provider version and resource schema have been checked.

### Acceptance tests

| Test                                                               | Required result                                                                                                                 |
| ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------- |
| Fresh/incognito browser visits `https://k8admin.cranoaklabs.org` | Access login appears before any Headlamp content.                                                                               |
| Email not on the exact allowlist                                   | No usable login PIN or application access; no Headlamp content.                                                                 |
| Approved email and valid PIN                                       | Access succeeds, then Headlamp requests Kubernetes authentication.                                                              |
| Access session present but no Kubernetes credential                | No authenticated Kubernetes data or administrative access.                                                                      |
| Restricted Kubernetes identity                                     | Only permitted actions succeed; unauthorized actions remain denied.                                                             |
| Missing, invalid, or wrong-audience Access JWT at connector        | Origin validation rejects the request.                                                                                          |
| Direct node address, alternate hostname, or unmatched tunnel route | Cannot bypass Access to reach Headlamp.                                                                                         |
| Dashboard functionality                                            | Assets, API requests, live watches, and any required exec/log streaming work through Access and the tunnel.                     |
| Network exposure                                                   | No new public Headlamp listener, NodePort, or cloud load balancer exists.                                                       |
| Cilium restrictions                                                | Intended connector access works; unrelated pod access is blocked, while required API/DNS/probes still work.                     |
| Connector restart or node restart                                  | Route recovers; document that a single node remains a single point of failure.                                                  |
| Recovery path                                                      | SSH API tunnel plus local Headlamp port-forward on `8081` remains usable, or a tested explicit recovery policy is documented. |

Useful read-only checks from the workstation:

```bash
export KUBECONFIG=~/.kube/oci-k3s-config
kubectl config current-context
helm -n kube-system status headlamp
helm -n kube-system get values headlamp
kubectl -n kube-system get deployment headlamp
kubectl -n kube-system get service headlamp -o yaml

# After implementation: inspect the redirect without following it.
# Expect an Access login redirect, not Headlamp HTML in an unauthenticated request.
curl --silent --show-error --dump-header - --output /dev/null \
  https://k8admin.cranoaklabs.org/
```

### Rollback and app1 scope

If validation fails, disable the published hostname route/remove its DNS record
and stop its connector as appropriate; retain restrictive Access policies until
public routing is confirmed removed. Do not remove Access protection while a
working public route remains. Preserve Helm-installed Headlamp and use SSH plus
local port `8081` for recovery.

`app1.cranoaklabs.org` can later use a second explicit route on the same tunnel,
but must have its own deliberate Access policy. Do not assume the `k8admin`
policy protects another hostname. If nginx is replaced by Hubble, treat Hubble
as an administrative UI and require Access before changing that origin.

## References

- [Cloudflare Access service tokens](https://developers.cloudflare.com/cloudflare-one/access-controls/service-credentials/service-tokens/)
- [cloudflared Access client flags and environment variables](https://github.com/cloudflare/cloudflared/blob/master/cmd/cloudflared/access/cmd.go)
- [Access application API scopes](https://developers.cloudflare.com/api/resources/zero_trust/subresources/access/subresources/applications/methods/create/)
- [Cloudflare Tunnel on Kubernetes](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/deployment-guides/kubernetes/)
- [Publish a self-hosted application with Access](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/self-hosted-public-app/)
- [Cloudflare One-time PIN](https://developers.cloudflare.com/cloudflare-one/integrations/identity-providers/one-time-pin/)
- [Tunnel origin parameters, including Protect with Access](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/origin-parameters/)
- [Cilium Ingress and non-LoadBalancer modes](https://docs.cilium.io/en/stable/network/servicemesh/ingress/)
- [Cilium Cluster Mesh](https://docs.cilium.io/en/stable/network/clustermesh/intro/)
