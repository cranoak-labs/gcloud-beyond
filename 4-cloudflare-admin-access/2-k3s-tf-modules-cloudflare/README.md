# OCI CKA Cloudflare

> **Beyond CKA: Building Real-World Kubernetes Platforms on OCI with Cloudflare Zero Trust**

This repository is part of the [Cranoaklabs Beyond Series](cranoakloabs.org)

The goal of the Beyond Series is to extend certification-level Kubernetes knowledge into practical platform engineering skills.

Many engineers complete the CKA and understand Kubernetes administration but still have gaps in infrastructure automation, remote access, cluster lifecycle management, and day-two operations. This repository focuses on bridging those gaps.

---

## License and Warranty

This project is released under the **Mozilla Public License 2.0 (MPL-2.0)**.

This repository, all source code, infrastructure code, documentation, examples, and configurations are provided **"AS IS"** without warranty of any kind, express or implied, including but not limited to warranties of merchantability, fitness for a particular purpose, and noninfringement.

Users are responsible for reviewing, testing, securing, and validating all code and configurations before using them in any environment.

See the `LICENSE` file for complete licensing details.

---

## What You Will Learn

The clusters and examples in this repository are designed to bridge the gap between Kubernetes administration and platform engineering.

The skills learned here are:

- Transferable to other cloud providers
- Transferable to hybrid and on-premises environments
- Applicable to real-world production platforms
- Built upon open-source technologies whenever possible

The journey begins with infrastructure provisioning using OpenTofu/Terraform and progresses into Kubernetes administration, security, access management, automation, and platform operations.

---

## Learning Path

Each section is numbered and builds on previous sections.

The recommended approach is to complete the sections in order.

As the repository evolves, additional sections may expand into topics such as:

- High Availability (HA)
- Helm
- Multi-cluster administration
- Kubeconfig management
- Platform operations
- Cloud-native security

---

## What This Repository Does Not Fully Cover

The CKA covers some concepts that overlap with CKAD, but it does not deeply cover all application-focused topics.

One notable example is Network Policies, which are introduced here but explored in greater depth within the **Beyond CKS** learning path.

Separate repositories are available for:

- Beyond CKAD
- Beyond CKS

Visit **Cranoaklabs** for additional learning paths and related content.

---

# Cluster Learning Path

## 1. K3s Base Cluster (Single Control Plane)

This section deploys a foundational K3s cluster and introduces secure operational access patterns that are portable across cloud and on-premises environments.

### Features

- Cloudflare Zero Trust access
- OCI Bastion for layered administrative access
- Headlamp for Kubernetes administration
- OpenTofu/Terraform deployment without modules
- Ansible-based K3s installation and bootstrapping

### Design Notes

The original implementation relied heavily on cloud-init for cluster provisioning.

While functional, it introduced unnecessary complexity and troubleshooting challenges.

The current approach uses:

- cloud-init only for initial operating system preparation
- Python installation for Ansible compatibility
- Ansible for cluster bootstrap and configuration management

This approach proved more reliable, maintainable, and easier to troubleshoot.

---

## 2. K3s Terraform Modules + Cloudflare

This section evolves the foundational cluster into a more maintainable and reusable platform.

### Features

- Refactors infrastructure into reusable OpenTofu/Terraform modules
- Implements OCI Bastion for secure SSH access
- Implements Cloudflare Zero Trust for Kubernetes administration
- Improves portability and operational consistency

### Portability Notes

#### OCI Bastion

Provides strong security controls but is OCI-specific.

#### Cloudflare Zero Trust

Provides security controls that are portable across:

- OCI
- AWS
- Azure
- Bare Metal
- Home Labs
- Hybrid environments

---

## Why Cloudflare?

Cloudflare is used throughout this repository because the patterns demonstrated are portable across cloud providers and on-premises environments.

The goal is not to teach a specific cloud platform. The goal is to teach repeatable operational patterns that can be applied regardless of where Kubernetes runs.

---

## Beyond CKA Philosophy

Passing the CKA demonstrates Kubernetes administration knowledge.

Operating real-world Kubernetes platforms requires additional skills including:

- Infrastructure as Code
- Secure remote access
- Cluster lifecycle management
- Automation
- Platform operations
- Multi-environment administration

This repository focuses on those skills and serves as a practical bridge between Kubernetes certification and platform engineering.
