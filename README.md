# Google Cloud Beyond

This repository contains a collection of standalone Google Cloud, Kubernetes, AI, security, and platform engineering demonstrations. These labs showcase practical solutions built with Google Cloud, Cloudflare, Kubernetes, Linux, automation, and AI technologies.

## See [labs.cranoak.org](labs.cranoak.org) for details doduments.

The documents in this repo can stand alone but the  [labs.cranoak.org](labs.cranoak.org) provides search and better layout for navigation.

## Current Demos

### gcloud-shared-cluster

A shared K3s cluster on Google Cloud that serves as the foundation for multiple platform engineering, security, and AI demonstrations. The environment establishes a DevOps, DevSecOps, and GitOps baseline that is consumed by other demonstrations in this repository.

The platform includes a hardened Rocky Linux image pipeline built with Packer and Ansible, applying CIS security controls during image creation. OpenSCAP is used to assess compliance and generate security validation reports prior to cluster deployment. The current implementation focuses on infrastructure hardening, security assessment, automation, and repeatable cluster deployment patterns.

### Rancher AI, SRE, and Security Agents

Demonstrates the next evolution of platform operations by combining AI-assisted Site Reliability Engineering (SRE) and security workflows. Building on the security baseline established by the shared cluster, these demonstrations explore how Rancher AI and intelligent agents can assist with compliance monitoring, security analysis, operational troubleshooting, automated remediation recommendations, and day-2 Kubernetes operations.

The goal is to move beyond static security assessment toward AI-assisted platform management, enabling teams to identify issues faster, improve operational efficiency, and strengthen security posture across cloud-native environments.

## Future Demonstrations

Additional labs will build on the shared cluster foundation and cover topics such as:

- AI inference workloads
- Kubernetes platform operations
- Observability and monitoring
- Site Reliability Engineering (SRE)
- Cloud-native security
- Multi-cloud connectivity
- Infrastructure automation
- Policy as Code
- Platform engineering workflows
- AI-assisted operations