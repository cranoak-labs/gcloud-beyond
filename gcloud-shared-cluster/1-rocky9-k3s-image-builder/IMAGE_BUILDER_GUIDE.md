# Rocky Linux 9 K3s Image Builder and OpenSCAP Guide

This guide covers building the image, creating a separate scan VM, and
retrieving its OpenSCAP reports. It does not create a K3s cluster.

## Prerequisites

- Packer, OpenTofu 1.9 or later, Ansible Core with `ansible-galaxy`, and
  the Google Cloud CLI installed on the workstation.
- Google Cloud CLI authentication and application default credentials with
  permissions to build images, manage the scan VM and firewall rules, and
  read and write the appropriate OpenTofu state.
- The shared project, state bucket, and base-network stack already created.
  The scan stack reads the shared network's remote-state outputs.
- Compute Engine API enabled. The Packer template uses the project's
  **default network**, not the shared VPC, and needs SSH access from the
  workstation to its temporary VM. Verify that network and an appropriate
  firewall rule for the VM's `ssh` tag exist before building.
- An SSH key pair for the scan VM. Direct SSH requires an allow rule for
  the workstation's public IPv4 address. IAP SSH additionally requires the
  IAP API and permission to use an IAP tunnel.

The examples use the configured project `cranoak-share-platform` and state
bucket `cranoak-org-tofu-state`. Packer and OpenTofu create billable resources.

## 1. Build the image

Run these commands from the `2-rocky9-k3s-image-builder` directory:

```bash
source ./setenv-packer.sh
packer init rocky9-cis.pkr.hcl
packer validate -var-file=variables.pkrvars.hcl rocky9-cis.pkr.hcl
packer build -var-file=variables.pkrvars.hcl rocky9-cis.pkr.hcl
```

Review `variables.pkrvars.hcl` and `setenv-packer.sh` before running. The
Packer project comes from the variable file; the environment script sets the
project for Google Cloud CLI commands. Keep them consistent. Packer downloads
its plugins during initialization and the required Ansible role and collections
during the build.

The build applies the Ansible Lockdown RHEL9-CIS role, prepares the host for
K3s, and installs the K3s binaries without configuring or starting K3s. The
default K3s channel is `stable`; pass `-var='k3s_channel=<channel>'` to both
`packer validate` and `packer build` to change it. The separate
`RHEL9-CIS-Audit` repository is not used by the build.

After the build completes, confirm that the timestamped image is ready:

```bash
gcloud compute images list \
  --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --format='table(name,family,status,creationTimestamp)'
```

## 2. Create the scan VM

The scan VM uses the latest image in the `rocky9-k3s-base` family and the
existing shared VPC. Its state is stored in
`cranoak-org-tofu-state` under `0-shared-platform-project/openscap-scan`,
separate from the project and base-network states.

From the image-builder directory:

```bash
cd terraform-openscap
source ./setenv-tofu.sh
tofu init
tofu validate
tofu plan -out=tfplan
tofu show tfplan
```

The setup script defaults to `~/.ssh/id_ed25519` and its `.pub` file. Set
`TF_VAR_private_key_path` and `TF_VAR_public_key_path` before sourcing it if
you use another pair. It detects your public IPv4 address for `TF_VAR_my_ip`
only when that variable is unset; if it is already set, check that it is your
current address in `/32` notation.

Review the plan before applying. Confirm the direct SSH rule and VM tag match
your public `/32`, and that the IAP rule targets the VM. Review SSH metadata:
the configured key may replace keys added manually through `gcloud`. A newer
image in the family can cause a VM replacement; stop and investigate any
unexpected replacement or other changes.

After approving the plan:

```bash
tofu apply tfplan
```

Applying also generates `inventory.ini` for Ansible. If your public IP
changes later, update `TF_VAR_my_ip`, then review and apply a new plan.

## 3. Retrieve the OpenSCAP assessment

On a newly created VM, the startup script installs `openscap-scanner` and
`scap-security-guide`, then runs the Rocky Linux 9 CIS Server Level 1
assessment once. Reports remain private under `/var/lib/openscap-scan` on
the VM. Reboots do not rerun a completed assessment; a failed execution can
be retried.

After the VM is reachable over direct SSH, run from `terraform-openscap`:

### 3.1 Run Ansible

```bash
ansible-playbook -i inventory.ini ansible/openscap.yml
```

The playbook installs the scanner if needed, waits for an ongoing startup
scan, runs it if no assessment has completed, and fetches the HTML report,
XML results, scanner log, and `exit-status` to
`openscap/reports/<instance>/<scan>/` on the workstation. The inventory uses
the VM's public IP and configured private key. The report directory is
Git-ignored; reports can contain system details and should remain private.

For an existing VM, run the playbook above. The OpenTofu configuration ignores
startup-script updates, so changing the template does not update that VM's
startup script or replace the VM solely to install the scanner.

Exit status `0` means the evaluated checks passed; `2` means one or more
checks failed. Other statuses indicate an execution error and make the playbook
fail. Review manual and not-applicable checks; a report is not a compliance
certification. The scan does not apply remediation.

For startup failures, check the VM's `google-startup-scripts.service` log and
the scanner's `scan.log` under `/var/lib/openscap-scan/runs/`. To inspect
available profiles on the VM:

```bash
oscap info /usr/share/xml/scap/ssg/content/ssg-rl9-ds.xml
```

#### 3.2 Display report.html using python

```bash
#  terraform-opensal directory
python3 -m http.server 8080 --directory ./openscap/reports

# Alternative:  from terraform-openscal directory

cd openscap/reports
python3 -m http.server 8080 
```
![alt text](./image-openscap-scan.png)

## 4. Connect to the VM

Run the following workstation commands from `terraform-openscap` after sourcing
`setenv-tofu.sh`:

```bash
export INSTANCE_NAME="$(tofu output -raw instance_name)"
export ZONE="$(tofu output -raw zone)"
export PROJECT_ID="$(tofu output -raw project_id)"
export SSH_USER="${TF_VAR_ssh_user:-rocky}"
export PUBLIC_IP="$(tofu output -raw public_ip)"
```

### Direct SSH

Use the private key corresponding to the public key in the plan:

```bash
ssh -i "$TF_VAR_private_key_path" "${SSH_USER}@${PUBLIC_IP}"
```

Or use `gcloud`:

```bash
gcloud compute ssh "${SSH_USER}@${INSTANCE_NAME}" \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --ssh-key-file="$TF_VAR_private_key_path"
```

Without `--ssh-key-file`, `gcloud compute ssh` defaults to
`~/.ssh/google_compute_engine`, which may differ from the configured key.
For a timeout, check the VM tag, firewall source range, and current public IP.
A timeout does not establish that SSH authentication works.

### SSH through IAP

```bash
gcloud compute ssh "${SSH_USER}@${INSTANCE_NAME}" \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --ssh-key-file="$TF_VAR_private_key_path" \
  --tunnel-through-iap
```

The IAP firewall rule allows TCP port 22 from `35.235.240.0/20` to the VM's
`openscap-scan` network tag. IAP connects to the private IP; the VM also has
a public IP for the direct SSH demonstration. The Ansible inventory uses
direct SSH, not IAP.


## 5. Manage image storage costs

Each `packer build` creates a new, separately billed image in the
`rocky9-k3s-base` family (`rocky9-k3s-base-<timestamp>`) and leaves older ones
in place; nothing deletes them automatically. Check what's accumulated and
prune anything you no longer need for rollback:

```bash
gcloud compute images list \
  --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --format='table(name,family,status,creationTimestamp)'
```

```bash
export KEEP=1
gcloud compute images list --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --sort-by='~creationTimestamp' \
  --format='value(name)' | tail -n +$((KEEP + 1)) | \
  xargs -r -I{} gcloud compute images delete {} --project="$PROJECT_ID" --quiet
```

`KEEP` is the number of most recent images to retain; raise it if you want to
keep older builds available for rollback. The scan VM's OpenTofu
configuration always picks up the latest image in the family, so deleting
older images does not affect it unless you need to roll back to one of them.

## CLI Commands

```bash
gcloud compute images list \
  --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --format='table(name,family,status,creationTimestamp)'
```

# Check an image's billable size

```bash
gcloud compute images describe "$IMAGE_NAME" \
  --project="$PROJECT_ID" \
  --format='value(name,diskSizeGb,archiveSizeBytes)'
```

# Delete old images, keeping the most recent N (default: 1)

```bash
export KEEP=1
gcloud compute images list --project="$PROJECT_ID" \
  --filter='family=rocky9-k3s-base' \
  --sort-by='~creationTimestamp' \
  --format='value(name)' | tail -n +$((KEEP + 1)) | \
  xargs -r -I{} gcloud compute images delete {} --project="$PROJECT_ID" --quiet
```

# Check the scan VM

The `openscap-scan` instance from step 2 is billed separately from image
storage while it's running:

```bash
gcloud compute instances list \
  --project="$PROJECT_ID" \
  --filter='name=openscap-scan' \
  --format='table(name,zone,machineType,status,networkInterfaces[0].networkIP,networkInterfaces[0].accessConfigs[0].natIP)'
```

# Delete the scan VM once its reports are retrieved

```bash
# Change if your VM is in a different zone
export ZONE="us-east1-b"
gcloud compute instances delete openscap-scan \
  --project="$PROJECT_ID" \
  --zone="$ZONE" \
  --quiet
```

This VM is managed by the `terraform-openscap` OpenTofu stack, so deleting it
with `gcloud` leaves it in OpenTofu state as a resource to recreate on the
next `tofu apply`. Prefer `tofu destroy` from `terraform-openscap` when you
also want OpenTofu to forget the VM; use the `gcloud` command above only for
a quick teardown when you plan to `tofu apply` a fresh VM anyway.
