Directions

1. The tofu modules are solid.
2. These are NOT individual sandboxes due to costs in OCI so same tofu backend works and probably keeps from creating to many vcns.  Same with cidr.  Same all the time
3. oci bastion and ansible change.  

- not using oci bastion for ansible inventory.  to early.  so inventory.ini has public ip.  Can test bastion later with kubectl/helm and even later ansible usage once stable.


## Cluster - Controlplane access

- build phase.  Use public ip restricted to myip.  this is reflected in ansible inventory.ini
- Oci bastion.  This can be tested with kubectl and reflected in .kubeconfig.
- Cloudflare ssh tunnel.  This can be tested more easily in kubectl with kubeconfig.
- Wirgegaurd I think conflicts with oci bastion.  dont use for now.

## kubeconfig

```yaml

- cluster:
# using regular public ip tunnel
    server: https://127.0.0.1:6446
    tls-server-name: controlplane-01

# using oci bastion tunnel
    server: https://127.0.0.1:6443
    tls-server-name: controlplane-01

# using oci cloudflare ssh tunnel
    server: https://127.0.0.1:6446
    tls-server-name: controlplane-01

```

## GOALS/Additions

### CLOUDFLARE SSH TUNNEL

-  extend cluster so it enables cloudflare ssh tunnel  
please read through kubeadm-cloudflare-wireguard-example 1. rough way to implement ssh proxy using wireguard.

There appears to be three items needed. 

1. cloudflare cloud update.  Most likely an extension for tofu
2. installation of cloudlare items on remote controlplane01.  probably ansible
3. installation of cloudlare items on local host.  probably shell scripts but could be ansible ????

Should cloudflare ssh tunnel be extended as another module with a complimentary ansible role and set-cloudflare-ssh-tunnel.sh

.kube/config update ?  can this be scripted safely.  IT CONNOT END UP IN github


### CLOUDFLARE Headlamp proxy 

see module/cloudflare-proxies.  this was tested before.  The complete build is in PUBLIC_RELEASE.../3-cloudflare-kubectl-proxy but most of it is cludter build..  

k8admin.cranoaklabs.org   should reach the headlamp ui.    

####### DON"T IMPLEMENT BELOW THIS LINE. IT IS INCOMPLETE ####

### Argocd - Prometheus& Grafana Extension (DON"T IMPLEMENT YET.)

MORE DETAIL COMING

I think this was already done and works.  

1. using ansible to bootstrap Argocd



update README.md.  

zero-trust-oci-bastion-base-cluter/
├── backend.tf             # single remote state (key "platform")
├── main.tf                # provider + module "network" + module "cluster"
├── variables.tf           # every input for both modules, in one place
├── outputs.tf
├── terraform.tfvars.example
├── setenv.sh               # exports TF_VAR_* + AWS_* backend creds
├── create_tofu_state.sh    # one-time remote-state bucket bootstrap
├── bastion-connect.sh      # creates an OCI Bastion Managed SSH session (preferred access path)
├── CLUSTER_BASE_ZERO_TRUST_GUIDE.md  # the one guide: build, Bastion access, Ansible, Headlamp
├── ansible/                 # playbooks, roles, and the generated inventory.ini
├── modules/
│   ├── oci-shared-network/      # reusable module: VCN, subnet, IGW, route table, Bastion
│   └── k3s-cluster-headlamp/    # reusable module: control-plane instance, security list, inventory render
├── oci-shared-network/    # just a README.md — no .tf files, no separate guide
└── k3s-cluster-headlamp/  # just a README.md + grafana2.png — no .tf files, no separate guide
```

