# Google Cloud Beyond

This repository contains a collection of standalone Google Cloud, Kubernetes, AI, security, and platform engineering demonstrations. These labs showcase practical solutions built with Google Cloud, Cloudflare, Kubernetes, Linux, automation, and AI technologies.

Complete documentation, architecture guides, and walkthroughs are available at **[labs.cranoak.org](https://labs.cranoak.org)**.

## Current Demos

### gcloud-shared-cluster

A shared K3s cluster on Google Cloud that serves as the foundation for multiple platform engineering, security, and AI demonstrations. The environment establishes a DevOps, DevSecOps, and GitOps baseline that is consumed by other demonstrations in this repository.

The platform includes a hardened Rocky Linux image pipeline built with Packer and Ansible, applying CIS security controls during image creation. OpenSCAP is used to assess compliance and generate security validation reports prior to cluster deployment. The current implementation focuses on infrastructure hardening, security assessment, automation, and repeatable cluster deployment patterns.

### Rancher AI, SRE, and Security Agents

Demonstrates the next evolution of platform operations by combining AI-assisted