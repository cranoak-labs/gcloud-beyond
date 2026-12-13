# K3s CIS Scanning README

This cluster is used as a test cluster for CIS security modeling.  It installs


- cilium CNI with Hubble
- Headlamp cluster management UI
- Optional Rancher ansible roll to install rancher.

## Usage

- [Build Base Cluster](./K3s_CIS_BASE_CLUSTER_GUIDE.md) to build cluster


## Next Steps 

- [CIS Cluster Scanning Guide](./2-cluster-cis-scanning/K3_CIS_CLUSTER_SCANNING_GUIDE.md)

### Cloudflare Zero Trust Options

- ssh tunnel
- secure headlamp GUI access through cloudflare


### Optional Cluster Features

- Argocd
- Prometheus/Grafana


## Quick Cluster Checks

See [gcloud-cli-checks.md](../gdloud-cli-checks.md)