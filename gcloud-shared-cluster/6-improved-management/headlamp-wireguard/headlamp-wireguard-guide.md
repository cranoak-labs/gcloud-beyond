# WireGuard Server - Operator Guide

Implements Path 2 from [headlamp/README.md](../headlamp/README.md) ("Headlamp
Desktop over WireGuard") - see that file for the architecture/"why" and how
this fits alongside the SSH-tunnel and Cloudflare Zero Trust paths. This
file is the "just tell me the commands" runbook.

!!! note "Design note: why WireGuard runs on the control plane, not a bastion"
    Hosting the WireGuard endpoint directly on the Rocky 9 control plane
    keeps this single-cluster demo simple with minimal infrastructure. If
    this ever expands to multiple clusters, migrate the WireGuard server
    to a dedicated bastion/gateway VM in front of the VPC instead.

## What this adds

- `cluster-build/ansible/roles/wireguard_server` - automates the
  server-side setup on the Rocky Linux 9 control plane: installs
  `wireguard-tools`, generates the server keypair once, renders
  `/etc/wireguard/wg0.conf`, enables IP forwarding, enables+starts
  `wg-quick@wg0`.
- **Not automated** (not reachable by this Ansible inventory - it's your
  own workstation): the WSL2/Windows client config and pointing
  `kubeconfig` at the internal IP + launching Headlamp Desktop)
  stay manual, documented below.

!!! note "GCP firewall rule for udp/51820"
    This VM has firewalld disabled (`2-cis-k3s-test-cluster`'s
    `node_prep` role - "handled via k3s-host-firewall and cloud security
    rules"), so the generic `firewall-cmd` steps from a standard WireGuard
    guide don't apply here. `cluster-build/main_wg.tf` now owns a
    `google_compute_firewall` resource (`allow_wireguard`) opening
    `var.wireguard_listen_port`/udp to the VM's `k3s` network tag, in the
    same state/project this stage already has access to - no separate
    Terraform stack needed. It defaults to allowing the whole internet
    (`var.wireguard_source_ranges = ["0.0.0.0/0"]`) since WireGuard's own
    handshake is the real authentication; narrow that variable to known
    client IPs if you want defense in depth.

!!! note "One-time setup: vault password file"
    `ansible.cfg` points `vault_password_file` at
    `~/.config/cranoaklabs/k3s-rancher-vault-pass`. Ansible checks that
    this file exists at startup even though the WireGuard role itself has
    no `vault.yml` to decrypt - so the first time you run
    `ansible-playbook` here on a given machine, create it once:
    ```bash
    mkdir -p ~/.config/cranoaklabs
    echo "<your vault password>" > ~/.config/cranoaklabs/k3s-rancher-vault-pass
    chmod 600 ~/.config/cranoaklabs/k3s-rancher-vault-pass
    ```
    Reuse the same password already protecting
    `2-cis-k3s-test-cluster/ansible/group_vars/kube_cluster/vault.yml` if
    you have it - it's one shared password across the repo. On a brand
    new machine with no existing password, any value unblocks *this*
    role specifically; just make it a real, remembered password before
    you create `grafana-cloud`'s `vault.yml`, which does hold a real
    secret.

## Rollout order (fresh apply, or after adding a peer)

1. **Regenerate `inventory.ini`** (also applies/updates the firewall rule):
   ```bash
   cd cluster-build
   source ./setenv-tofu.sh
   tofu init
   tofu apply
   ```
>NOTE you may get tofu state lock error.  run `tofu force-unlock 1797340141173844` replace ID with yours.

2. **Apply the WireGuard server role**:
   ```bash
   ansible-playbook -i inventory.ini ansible/wireguard-install.yml
   ```
   The final task reports the server's public key and `<public_ip>:51820`
   endpoint - save both, you'll need them for the client config below.

## Adding your workstation as a peer

1. **Generate a client keypair** on WSL2 Ubuntu:

   If you already have the client keypair you want to use, skip key
   generation: these commands overwrite files with the same names.

   ```bash
   sudo apt update && sudo apt install -y wireguard
   mkdir -p ~/.wireguard
   chmod 700 ~/.wireguard
   umask 077
   wg genkey | tee ~/.wireguard/client-private.key | wg pubkey > ~/.wireguard/client-public.key
   cat ~/.wireguard/client-public.key
   ```
2. **Add yourself to `ansible/group_vars/kube_cluster/vars.yml`** on the
   machine running the playbook. Paste the client **public** key from
   the previous step, not the server's public key or the client's private key:

   ```yaml
   wireguard_peers:
     - name: <your-workstation-name>
       public_key: "<~/.wireguard/client-public.key contents>"
       allowed_ips: "10.100.0.2/32"
   ```
   `allowed_ips` is the client's tunnel address, not its public IP.
   To find the client's public IPv4 address for a restricted firewall
   source range, run `curl -4 ifconfig.me` from the client.
3. **Re-run the playbook** from `cluster-build` after saving the file:

   ```bash
   ansible-playbook -i inventory.ini ansible/wireguard-install.yml
   ```

   A configuration change re-templates `wg0.conf` and restarts the
   service; server keys are untouched.
4. **Write the client's own `~/.wireguard/wg0.conf`**, using the server
   public key and endpoint reported by the playbook. To retrieve the
   server public key again from `cluster-build`:

   ```bash
   export CONTROLPLANE_IP="$(tofu output -raw public_ip)"
   ssh rocky@"$CONTROLPLANE_IP" 'sudo cat /etc/wireguard/server-public.key'
   ```

   Replace the placeholders with actual values:
   ```ini
   [Interface]
   PrivateKey = <~/.wireguard/client-private.key contents>
   Address = 10.100.0.2/24

   [Peer]
   PublicKey = <server public key>
   Endpoint = <server public_ip>:51820
   AllowedIPs = 10.100.0.0/24,10.0.0.0/8
   PersistentKeepalive = 25
   ```

   The client's private key is placed directly in this file. Keep both
   files private; do not share their contents. Restrict the config's
   permissions after saving it:

   ```bash
   chmod 600 ~/.wireguard/client-private.key ~/.wireguard/wg0.conf
   ```
5. **Bring the tunnel up and test it**:

   Check for an existing `wg0` first with `sudo wg show interfaces`;

   only one interface with that name can be active at a time.
   ```bash
   sudo wg-quick up ~/.wireguard/wg0.conf
   ping -c 3 10.100.0.1
   sudo wg show wg0
   ```

   `wg-quick` uses the supplied path; `sudo wg-quick up wg0` instead
   reads `/etc/wireguard/wg0.conf`. When finished, stop this tunnel with
   `sudo wg-quick down ~/.wireguard/wg0.conf`.

!!! note "Windows + WSL2 routing"
    Windows desktop apps (Headlamp Desktop) don't automatically route
    `10.100.0.0/24` into the WSL2 virtual network adapter. For Headlamp
    Desktop, import `wg0.conf` into the native **WireGuard for Windows**
    client (`winget install WireGuard.WireGuard`) and activate it there.
    Stop the WSL tunnel before using the same client configuration on
    Windows; do not run the same peer simultaneously in both.

## Connect `kubeconfig` and Headlamp Desktop

1. Use a kubeconfig whose `server:` points to the control plane over
   WireGuard rather than `127.0.0.1`. For the default server address,
   the cluster entry can use:

   ```yaml
   server: https://10.100.0.1:6443
   tls-server-name: k3s-vm
   ```

   Keep an existing reachable server address if it already works; it
   does not need changing just to add `tls-server-name`. The TLS server
   name must match a name in the API server's certificate.

   To preserve a separate SSH-tunnel configuration, optionally copy it
   before changing the server address. The following example assumes the
   existing config is `~/.kube/gcp-k3s-config` and its cluster is named
   `default`. If the destination already exists, use your existing file
   or choose a different name rather than overwriting it.

   ```bash
   cp -i "$HOME/.kube/gcp-k3s-config" "$HOME/.kube/gcp-k3s-wireguard-config"
   chmod 600 "$HOME/.kube/gcp-k3s-wireguard-config"
   export KUBECONFIG="$HOME/.kube/gcp-k3s-wireguard-config"
   kubectl config set-cluster default --server=https://10.100.0.1:6443
   kubectl config set-cluster default --tls-server-name=k3s-vm
   ```

   Replace `default` with the actual cluster name if different. Once
   the WireGuard handshake is working, test the selected config:

   ```bash
   kubectl get nodes
   ```

   To switch back to the original config:

   ```bash
   export KUBECONFIG="$HOME/.kube/gcp-k3s-config"
   ```
2. Point Windows' `KUBECONFIG` at the WireGuard config (PowerShell),
   adjusting the distribution, username, and filename as needed:

   ```powershell
   [Environment]::SetEnvironmentVariable(
     "KUBECONFIG",
     "\\wsl$\Ubuntu-24.04\home\<user>\.kube\gcp-k3s-wireguard-config",
     "User"
   )
   ```
3. Launch or restart Headlamp Desktop after setting `KUBECONFIG`. It can
   use that context when the Windows WireGuard tunnel is active.

## Verifying it works

```bash
# on the client
ping -c 3 10.100.0.1
sudo wg show wg0
kubectl get nodes
```

In the `wg` output, look for a recent `latest handshake` and received
bytes under the server peer. From `cluster-build`, inspect the server's
interface and configured peers with:

```bash
ansible -i inventory.ini control_plane -b -m command -a 'wg show wg0'
```

## Troubleshooting

??? bug "Handshake never completes"
    Check `sudo wg show wg0` on the client and the Ansible command above
    on the server. The server's peer public key must match the client's
    interface public key, and the client's peer public key must match the
    server's interface public key. If the server has the wrong client key,
    update `wireguard_peers` and rerun the playbook.

    If the keys match, confirm `tofu apply` in `cluster-build` has run
    since the `allow_wireguard` firewall rule was added (`tofu output
    wireguard_firewall_rule` should print `allow-wireguard`), and that
    `udp/51820` is reachable from your client's network - some corporate/
    hotel networks block outbound UDP entirely, which looks identical to
    a missing firewall rule from the client side.

??? bug "`kubectl get nodes` times out over the tunnel but `ping` works"
    The WireGuard tunnel itself is up, but `kubeconfig`'s `server:` still
    points at `127.0.0.1:6443` (left over from the SSH-tunnel path) or
    the wrong IP - it needs the control-plane's reachable WireGuard
    address or a reachable internal IP covered by `AllowedIPs`. Also
    check that the API server listens on the selected address.

## Running the tunnel natively on Windows (for Headlamp Desktop)

Headlamp Desktop is a native Windows app, not a WSL2 process. WSL2's `wg0`
lives in the WSL network namespace, so even though `kubectl` works fine
from inside WSL once that tunnel is up, Windows apps can't reach through
it - Headlamp Desktop needs its own tunnel from the native **WireGuard for
Windows** client (see the "Windows + WSL2 routing" note above).

Reuse the same `dave-windows11` peer identity already generated in WSL
(`~/.wireguard/wg0.conf`) and already registered on the server in
`ansible/group_vars/kube_cluster/vars.yml` - don't generate a second
keypair for the same workstation. Since the server only tracks one active
endpoint per peer, only one side (WSL or native Windows) can hold this
tunnel up at a time.

1. **Install WireGuard for Windows**:
   ```powershell
   winget install WireGuard.WireGuard
   ```
2. **Stop the WSL tunnel** so the peer isn't active in two places at
   once:
   ```bash
   sudo wg-quick down ~/.wireguard/wg0.conf
   ```
3. **Copy the existing client config to Windows**, keeping the private

   Turning powershell into linux

   ```powershell
   # same as set -o vi
   Set-PSReadLineOption -EditMode Vi

   # install neo vim 
   winget install Neovim.Neovim
   ```
   >NOTE: restart shell after install

   key unchanged. From PowerShell (adjust the distro name):
   ```powershell
   cd $HOME 
   # no mkdir -p
   if (!(Test-Path .\wireguard)) {
    mkdir .\wireguard
   }
   wsl cat ~/.wireguard/wg0.conf > .\wireguard\dave-windows11.conf

   ```
   Paste the output as-is into a new file, e.g.
   `C:\Users\<you>\wireguard\dave-windows11.conf`. It should match the
   WSL file's `[Interface]`/`[Peer]` values exactly (same `PrivateKey`,
   `Address = 10.100.0.2/24`, server `PublicKey`, and `Endpoint`).
4. **Import and activate it** in the WireGuard GUI: "Import tunnel(s)
   from file" -> select that `.conf` -> "Activate".
![alt text](image.png)

5. **Verify** from PowerShell:
   ```powershell
   ping 10.100.0.1
   curl.exe -k https://10.100.0.1:6443/version
   ```
   A Kubernetes version response confirms Headlamp Desktop can reach the
   API server directly over the tunnel.
6. **Point Headlamp Desktop's `KUBECONFIG` at the WireGuard config**
   (copy `~/.kube/gcp-k3s-wireguard-config` to Windows, or reference it
   over `\\wsl$`, per step 2 of "Connect `kubeconfig` and Headlamp
   Desktop" above), then restart Headlamp Desktop.

![alt text](image-2.png)
![alt text](image-1.png)

To switch back to the WSL side later, deactivate the tunnel in the
Windows GUI first, then bring it back up in WSL:
```bash
sudo wg-quick up ~/.wireguard/wg0.conf
```

!!! warning "Private key hygiene"
    `~/.wireguard/wg0.conf`'s `PrivateKey` is a secret - copy it directly
    between your own machines, never paste it into chats, issues, PRs, or
    any other shared/logged channel. If it's ever been exposed that way,
    rotate it: generate a new keypair, update the `public_key` in
    `vars.yml` for the `dave-windows11` peer, rerun
    `ansible-playbook -i inventory.ini ansible/wireguard-install.yml`,
    and rewrite both the WSL and Windows `wg0.conf` files with the new
    private key.

## Known follow-ups (not yet done)

- [x] Confirm the client handshake and `kubectl` access over the tunnel.
      Verified from the WSL client: `wg show wg0` reports a fresh
      handshake with the server, `ping 10.100.0.1` succeeds, and
      `KUBECONFIG=~/.kube/gcp-k3s-wireguard-config kubectl get nodes`
      returns `k3s-vm` as `Ready`.
- [x] Confirm the native Windows WireGuard client + Headlamp Desktop path
      end-to-end. Verified: the `dave-windows11` tunnel shows Active in
      the WireGuard for Windows GUI with a live handshake, and Headlamp
      Desktop (pointed at the `gcp-k3s-wireguard-config` kubeconfig)
      loads the `gcf-wireguard` cluster overview with nodes and pods.
- [ ] Once working end-to-end, update
      [headlamp/README.md](../headlamp/README.md)'s Path 2 from
      "planned" to "working," matching how Path 1 (SSH tunnel) is
      labeled.
