# Rancher AI Liz

## Purpose

Rancher AI Liz is a future platform initiative intended to provide AI-assisted security, operations, and platform engineering capabilities for Rancher-managed Kubernetes environments.

Liz is not designed to replace existing security controls, cluster management platforms, or DevSecOps workflows. Instead, Liz is intended to operate on top of established platform capabilities and provide intelligence, recommendations, automation, and operational assistance.

The guiding principle is:

> Secure and observable platforms first. AI-assisted operations second.

---

# Architectural Assumptions

The Rancher AI Liz initiative is based on several assumptions.

## Rancher Already Provides a Security Foundation

Rancher and RKE2 provide a substantial security and management framework for Kubernetes environments.

This includes:

- Centralized cluster management
- Role-based access control (RBAC)
- Kubernetes policy enforcement
- Cluster lifecycle management
- Multi-cluster visibility
- Secure Kubernetes distribution (RKE2)
- Integration with enterprise identity providers

Because Rancher already addresses a large portion of the platform security model, Liz does not need to recreate or replace these capabilities.

This significantly reduces the security scope that AI agents must understand and manage.

---

## DevSecOps Must Exist Before AI Operations

AI systems are most effective when operating against well-defined and repeatable workflows.

Before Rancher AI Liz can provide meaningful value, the following capabilities should exist:

- Infrastructure as Code (Terraform/OpenTofu)
- GitOps workflows
- Continuous Integration pipelines
- Continuous Delivery pipelines
- Container image scanning
- Vulnerability management
- Cluster provisioning standards
- Compliance reporting
- CIS benchmarking
- Policy enforcement
- Audit logging
- Operational runbooks

Without these capabilities, AI agents would be attempting to compensate for missing operational maturity.

Liz should enhance existing workflows rather than become the workflow itself.

---

## Reduced Scope Creates Better AI Agents

As platform responsibilities are delegated to Rancher, RKE2, and supporting DevSecOps tooling, the operational footprint becomes smaller and better defined.

This allows Liz agents to focus on high-value activities such as:

- Security posture analysis
- Intelligent recommendations
- Troubleshooting assistance
- Operational guidance
- Platform observability
- Capacity planning
- Compliance interpretation
- Documentation generation
- Knowledge discovery

The objective is not to automate everything.

The objective is to provide informed assistance to platform engineers and operators.

## Examples of Security Scope Reduction

One of the primary architectural benefits of Rancher and managed Kubernetes platforms is the reduction of the security scope that platform teams and AI agents must manage directly.

### Example 1: RKE2

Without RKE2, a platform team must secure and maintain many Kubernetes components individually, including:

- etcd
- API Server
- Scheduler
- Controller Manager
- Cluster networking
- Certificate management
- Node registration
- Kubernetes version management

RKE2 provides a security-focused Kubernetes distribution that standardizes many of these operational concerns and ships with hardened defaults.

As a result, the Liz platform can focus on:

- Compliance analysis
- Vulnerability assessment
- Policy validation
- Operational recommendations
- Cluster health insights

rather than implementing foundational Kubernetes security controls.

The security responsibility shifts from building a secure Kubernetes platform to validating and operating a secure Kubernetes platform.

### Example 2: Managed Kubernetes (GKE, AKS, and EKS)

The same security-scope reduction occurs when using managed Kubernetes services.

For example, Google Kubernetes Engine (GKE) assumes responsibility for many control-plane security functions, including:

- Control plane operations
- API server management
- Certificate management
- High-availability control plane architecture
- Control plane patching
- Infrastructure monitoring

This significantly reduces the operational burden placed on platform engineering teams.

The same architectural principle applies to:

- Google Kubernetes Engine (GKE)
- Azure Kubernetes Service (AKS)
- Amazon Elastic Kubernetes Service (EKS)

Although implementation details vary between cloud providers, all three services reduce the number of security controls that must be implemented and operated directly by cluster administrators.

For the Liz platform, this means greater focus can be placed on:

- Security posture management
- Workload security
- Compliance reporting
- Cost and capacity analysis
- AI workload observability
- Platform engineering assistance

rather than low-level Kubernetes infrastructure management.

### Impact on Rancher AI Liz

The objective of Rancher AI Liz is not to become another Kubernetes distribution, control plane, or security platform.

Instead, Rancher AI Liz is intended to operate above these layers and provide intelligence, visibility, recommendations, and automation.

As the underlying platform becomes more secure and more standardized through RKE2, GKE, AKS, EKS, and Rancher, the scope of responsibility for Liz becomes smaller, better defined, and ultimately more valuable.

## Non-Goals

Rancher AI Liz is not intended to:

- Replace Rancher
- Replace Kubernetes
- Replace DevSecOps pipelines
- Replace vulnerability scanners
- Replace compliance tools
- Replace observability platforms
- Automatically remediate production systems without approval

Liz is intended to augment platform engineering operations through intelligence, analysis, recommendations, and automation.