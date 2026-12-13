# k3s Platform Security Demo

## Security, Compliance & Zero Trust

This demo showcases the implementation of security, compliance, and zero-trust principles across Linux, Kubernetes, cloud, and hybrid environments. The focus is on building a practical security foundation using open-source and cloud-native technologies while aligning platform controls with industry-recognized security and compliance frameworks.

The demonstration begins with Linux hardening using CIS Benchmarks and security assessment through OpenSCAP. From there, security controls are extended into Kubernetes environments including K3s, RKE2, and Google Kubernetes Engine (GKE), with tools such as kube-bench used to validate cluster configurations against established security standards.

Identity and access management capabilities are implemented using Keycloak, OAuth2, and OpenID Connect (OIDC) to demonstrate modern authentication, authorization, and federation patterns. Secrets management is addressed through OpenBao, HashiCorp Vault, and External Secrets Operator, providing secure distribution and lifecycle management of sensitive information.

Policy-driven governance is demonstrated using Kyverno and Gatekeeper to enforce security requirements and operational standards across Kubernetes workloads. Network security and zero-trust connectivity are implemented using Cilium, 

### Platform Security Domains Covered

| Domain                            | Technologies                              |
| --------------------------------- | ----------------------------------------- |
| **Linux Security**                | CIS Benchmarks, OpenSCAP                  |
| **Kubernetes Security**           | K3s, RKE2, GKE, kube-bench                |
| **Identity & Access Management**  | Keycloak, OAuth2, OIDC                    |
| **Secrets Management**            | OpenBao, Vault, External Secrets Operator |
| **Policy & Governance**           | Kyverno, Gatekeeper                       |
| **Network Security & Zero Trust** | Cilium, WireGuard, Cloudflare             |
| **Compliance Frameworks**         | CIS, NIST, FedRAMP, HIPAA                 |

---

### Cloudflare Front End Zero Trust

This demo showcases a modern platform security architecture built on Kubernetes, Cloudflare Zero Trust, and cloud-native observability tooling. The environment demonstrates how organizations can secure administrative interfaces, application workloads, and operational tooling without exposing public load balancers or relying on traditional VPN solutions.

Cloudflare Zero Trust provides identity-aware access to platform services through Cloudflare Access and Cloudflare Tunnel. Administrative interfaces such as Headlamp, Grafana, Argo CD, and Prometheus are protected behind Cloudflare authentication policies and are only accessible to authorized users.

Within the Kubernetes cluster, Cilium provides networking, policy enforcement, service routing, and network observability. The Cilium Gateway API serves as the primary ingress layer for internal services, while Hubble provides visibility into network flows and security policies.

Observability is provided through Grafana, Prometheus, and Grafana Alloy. GitOps workflows are managed through Argo CD, while Headlamp provides a simplified Kubernetes management interface for cluster operations.

Although deployed using Linux-based cloud infrastructure, the architectural patterns demonstrated throughout this project are portable and applicable to on-premises, hybrid-cloud, and multi-cloud environments. The focus is on implementing platform engineering and security best practices that can be consistently applied regardless of the underlying infrastructure provider.

## Architecture Flow

```text
Cloudflare Zero Trust
├── Cloudflare Access
└── Cloudflare Tunnel
        │
    cloudflared
        │
        ▼
Cilium Gateway
        │
 ┌──────┼─────────┬─────────┐
 ▼      ▼         ▼         ▼
Headlamp Grafana ArgoCD Prometheus
```

## Components

| Component               | Purpose                                                        |
| ----------------------- | -------------------------------------------------------------- |
| Cloudflare Access       | Identity-aware access control for web applications             |
| Cloudflare Tunnel       | Private application connectivity without public load balancers |
| cloudflared             | Tunnel connector running inside the Kubernetes cluster         |
| Cilium Gateway API      | Kubernetes service routing and application exposure            |
| Cilium Network Policies | Zero-trust workload communication                              |
| Hubble                  | Network observability and flow visibility                      |
| Headlamp                | Kubernetes cluster management UI                               |
| Grafana                 | Dashboards and visualization                                   |
| Prometheus              | Metrics collection and monitoring                              |
| Grafana Alloy           | Metrics, logs, and telemetry collection                        |
| Argo CD                 | GitOps deployment and application management                   |

## Example Service Endpoints

| Service    | Hostname                        |
| ---------- | ------------------------------- |
| Headlamp   | headlamp.platform.cranoak.org   |
| Grafana    | grafana.platform.cranoak.org    |
| Argo CD    | argocd.platform.cranoak.org     |
| Prometheus | prometheus.platform.cranoak.org |
| Hubble UI  | hubble.platform.cranoak.org     |

## Key Security Objectives

- Eliminate public load balancers for administrative interfaces
- Implement identity-aware access using Cloudflare Zero Trust
- Secure cluster ingress through Cilium Gateway API
- Centralize observability and monitoring
- Adopt GitOps deployment workflows
- Enable network visibility through Hubble
- Apply zero-trust networking principles throughout the platform
- Demonstrate portable security patterns suitable for cloud, hybrid, and on-premises environments

---
## Cloudflare 

platform.cranoak.org wild card domain and seperate hostnames

platform.cranoak.org

grafana.platform.cranoak.org
  -> Cloudflare Access
     -> Require MFA

argocd.platform.cranoak.org
  -> Cloudflare Access
     -> Require MFA
     -> Require specific email

headlamp.platform.cranoak.org
  -> Cloudflare Access
     -> Admins only
     
>Avoid path based routing issues.  platform.cranoak.org/grafana 

### Create Four Hostnames:

headlamp.platform.cranoak.org
argocd.platform.cranoak.org
grafana.platform.cranoak.org
prometheus.platform.cranoak.org
# Shared Platform Engineering Project

This project provides the foundational platform components used by all downstream
Google Cloud demonstrations in this repository.

# IMPORTANT CHANGE

This is all moving to zensical.

## INDEX

- [Shared Project Overview - This Document](./README.md)
- [Implementation Guide](./SHARE_IMPLEMENTATION_GUIDE.md)
- [Rancher AI Platform (Overall Project)](./RANCHER_AI_PLATFORM.md)
## Shared Project

The Shared Project is a dedicated Google Cloud project that serves as the platform engineering landing zone for this repository.

It emulates how a centralized platform engineering team provisions, secures, validates, and operates shared Kubernetes infrastructure that supports downstream application, platform, and AI workloads.

The project provides an isolated environment where platform engineers can validate networking, security, compliance, SRE practices, and Kubernetes operational models before promoting them to higher environments.

### The Platform Foundation Establishes

- Shared Google Cloud resources
- OpenTofu/Terraform remote state storage
- CIS-aligned networking
- Hardened Rocky Linux images
- K3s validation environments

These artifacts are consumed by later projects including containerized applications, K3s deployments, Google Kubernetes Engine (GKE) environments, and future AI platform initiatives.

---

## Special Security Note

This project is not intended to be a complete security remediation framework, security program, or end-to-end DevSecOps implementation.

The purpose of this project is to establish a secure platform foundation that can be consumed by later Google Cloud, Kubernetes, AI, and Rancher-based workloads.

Security activities in this project focus on:

- CIS-aligned infrastructure
- Hardened Rocky Linux images
- K3s and Kubernetes validation environments
- Foundational security workflows
- Platform engineering best practices

The broader Rancher AI vision includes two complementary areas:

- Secure Kubernetes platforms (RKE2, GKE, AKS, and EKS) for AI workloads such as vLLM
- Rancher AI Liz, an AI-assisted platform engineering and operations layer

This project primarily addresses the first area by establishing secure, repeatable, and validated platform foundations.

A primary design goal is to reduce the security and operational scope that future Rancher AI Liz agents must understand and manage.

By standardizing platform engineering practices and leveraging secure Kubernetes distributions and managed Kubernetes services, the Liz platform can focus on intelligence, analysis, observability, and operational assistance rather than foundational infrastructure controls.

The architecture, goals, and scope of Rancher AI Liz are documented separately in:

- [RANCHER_AI_PLATFORM.md](./RANCHER_AI_PLATFORM.md)

### Why Separate Documents?

Rancher, RKE2, and managed Kubernetes platforms already provide significant security and operational capabilities. Before introducing AI-assisted operations, a mature platform engineering and DevSecOps foundation must exist.

As platform responsibilities are delegated to Rancher, RKE2, GKE, AKS, and EKS, the security and operational scope becomes smaller and more clearly defined. This allows Rancher AI Liz to focus on:

- Security posture analysis
- Compliance interpretation
- Operational recommendations
- Troubleshooting assistance
- Platform observability
- Knowledge discovery

rather than implementing foundational platform security controls.

For additional details, see:

- [RANCHER_AI_PLATFORM.md](./RANCHER_AI_PLATFORM.md)

---

## Project Structure

> **NOTE:** Each directory contains its own tooling, configuration, and `setenv` script. Project numbering indicates dependency order and recommended execution sequence.

```text
0-shared-platform-project
├── 0-create-project-shared      # Shared OpenTofu state bucket and Google Cloud project
├── 1-base-network-cis           # Shared VPC and CIS-aligned networking foundation
├── 2-rocky9-k3s-image-builder   # CIS-hardened Rocky Linux images with K3s and OpenSCAP
├── 3-cis-k3s-test-cluster       # K3s validation cluster with Kubernetes security testing
└── README.md
```

---

## 0-create-project-shared

Creates the shared Google Cloud project used by the platform engineering foundation.

### Responsibilities

- Create the Google Cloud project
- Enable required Google Cloud APIs
- Create OpenTofu/Terraform remote state storage
- Configure service accounts
- Configure baseline IAM permissions
- Establish shared project configuration

### Outputs

- Shared platform project
- Remote state bucket
- Platform service accounts
- Common IAM configuration

---

## 1-base-network-cis

Builds the foundational network architecture and security controls used throughout the platform.

### Responsibilities

- Create Virtual Private Cloud (VPC) networking
- Create subnets
- Configure firewall policies
- Configure routing
- Enable logging and monitoring integrations
- Implement CIS-aligned network controls

### Outputs

- Shared VPC
- Platform networking
- Security policies
- Firewall configuration

---

## 2-rocky9-k3s-image-builder

Builds reusable CIS-hardened Rocky Linux 9 images.

### Responsibilities

- Build Rocky Linux 9 golden images
- Apply CIS hardening controls
- Configure operating system security baselines
- Execute OpenSCAP compliance scans
- Install K3s prerequisites
- Publish validated images

### Outputs

- CIS-hardened Rocky Linux image
- Compliance reports
- Reusable platform image artifacts

---

## 3-cis-k3s-test-cluster

Validates the hardened images within a functional Kubernetes environment.

### Responsibilities

- Deploy infrastructure from the hardened image
- Bootstrap a K3s cluster
- Validate node health
- Verify image functionality
- Execute platform smoke tests
- Support image promotion decisions

### Outputs

- Validated K3s cluster
- Test results
- Verified platform image

---

## Build Progression

```text
0-create-project-shared
          ↓
1-base-network-cis
          ↓
2-rocky9-k3s-image-builder
          ↓
3-cis-k3s-test-cluster
```

Each project builds upon artifacts produced by the previous project.

---

## Platform Engineering Lifecycle

1. Create the shared platform project.
2. Build the secure networking foundation.
3. Produce CIS-hardened Rocky Linux images.
4. Validate the images using K3s.
5. Promote validated platform artifacts.
6. Consume shared platform services from downstream projects.
7. Repeat the lifecycle as security and platform requirements evolve.

The outcome is a reusable set of platform assets, security controls, operational practices, and Kubernetes patterns that can be leveraged by future Google Cloud, Rancher, AI, and platform engineering initiatives.