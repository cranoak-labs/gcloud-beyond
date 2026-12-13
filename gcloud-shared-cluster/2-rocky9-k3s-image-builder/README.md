# Rocky Linux 9 K3s Base Image Builder

This project builds a Rocky Linux 9 Compute Engine image with CIS hardening and
the K3s binaries installed. K3s is not configured or started; creating a
cluster is a separate step.

The `terraform-openscap` stack creates a separate VM from the image to run a
Rocky Linux 9 CIS Server Level 1 assessment. Ansible retrieves its reports to
the workstation. A report is an assessment, not a compliance certification.

See the [image builder guide](./IMAGE_BUILDER_GUIDE.md) for prerequisites and
the complete Packer, OpenTofu, SSH, and OpenSCAP workflow.
