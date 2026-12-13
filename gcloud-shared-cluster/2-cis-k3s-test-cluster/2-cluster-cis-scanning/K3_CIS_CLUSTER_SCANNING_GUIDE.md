# K3s CIS assessment with kube-bench

The `kube_bench` Ansible role (`../ansible/roles/kube_bench/`) installs
kube-bench and its benchmark definitions on the control-plane node. It runs
automatically as part of `cluster-bootstrap.yml`, tagged `kube_bench`. To
install or restore it on its own, from the `3-cis-k3s-test-cluster` directory:

```bash
ansible-playbook -i inventory.ini ansible/cluster-bootstrap.yml --tags kube_bench
```

The kube-bench version and benchmark come from `kube_bench_version` and
`kube_bench_benchmark` in `../ansible/roles/kube_bench/defaults/main.yml`
(currently `0.17.0` and `k3s-cis-1.11`).

## Run a scan

Run the scan from your workstation, from the `3-cis-k3s-test-cluster`
directory — not over a direct SSH session on the VM:

```bash
ansible-playbook -i inventory.ini ansible/kube-bench-scan.yml
```

This installs kube-bench if needed (reusing the `kube_bench` role), runs the
benchmark with `--targets master,node,policies`, and fetches the results to
`2-cluster-cis-scanning/kube-bench-scans/<node>/<timestamp>/` on your
workstation:

- `kube-bench.json` — the full results as structured JSON (kube-bench's
  `--json` mode replaces its normal text output rather than adding to it, so
  there is no separate plain-text log from the scan itself)
- `exit-status` — kube-bench's exit code (`0` means all checks passed; a
  non-zero code means one or more checks failed)
- `summary.txt` — a human-readable summary generated locally from
  `kube-bench.json` by [kube-bench.py](../kube-bench.py); regenerate it for
  any past run with:

  ```bash
  python3 kube-bench.py kube-bench-scans/<node>/<timestamp>/kube-bench.json
  ```

That directory is Git-ignored: reports can disclose host and cluster details
and should remain private.

Before relying on results, confirm the installed K3s version is one the
selected benchmark actually supports:

```bash
ansible -i inventory.ini control_plane -b -m command -a '/usr/local/bin/k3s --version'
```

[kube-bench's platform matrix](https://github.com/aquasecurity/kube-bench/blob/v0.17.0/docs/platforms.md)
and k3s's own [CIS 1.11 self-assessment guide](https://docs.k3s.io/security/self-assessment-1.11)
both scope `k3s-cis-1.11` to **K3s v1.29–v1.32 specifically** — not "latest."
The Packer image defaults to the `stable` K3s channel, which at the time of
writing is v1.37.3, outside that range. Do not treat results for an
unsupported version as a compliance determination; either pin the image to
a supported K3s version, or treat findings as informational until kube-bench
publishes a benchmark for your version.

kube-bench's K3s benchmark does not provide an automatic Level 1-only
selection, and neither does k3s's self-assessment guide (it only reports
Pass/Not Applicable/Warn per control). The actual CIS Level 1/Level 2
designations come from the CIS Kubernetes Benchmark PDF itself (free
registration at [cisecurity.org](https://www.cisecurity.org/benchmark/kubernetes)).
Map findings in `kube-bench.json`/`summary.txt` to that profile and review
manual and skipped checks against the corresponding K3s/CIS guidance. The
single-node K3s default datastore is SQLite, not embedded etcd; assess
datastore-specific controls separately if that configuration changes.

kube-bench reports findings but does not remediate them.
