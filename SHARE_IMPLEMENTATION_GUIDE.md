# SHARED_IMPLEMENTATION_GUIDE.md

This guide provides a high-level overview of the Shared Platform Engineering Project.

Each subdirectory is designed to be independently consumable and contains its own implementation documentation, architecture notes, and deployment procedures. This guide focuses on how the individual projects work together to create a shared platform engineering foundation.

## Project Structure

> **NOTE:** Each directory contains its own tooling, configuration, and `setenv` script. Project numbering indicates dependency order and recommended execution sequence.

```text
0-shared-platform-project
├── 0-create-project-shared      # Shared OpenTofu state bucket and Google Cloud project
├── 1-base-network-cis           # Shared VPC and CIS-aligned networking foundation
├── 2-rocky9-k3s-image-builder   # CIS-hardened Rocky Linux images with K3s and OpenSCAP
└── 3-cis-k3s-test-cluster       # K3s validation cluster with Kubernetes security testing
```

## Google Cloud Project: cranoak-share-platform

The `cranoak-share-platform` Google Cloud project serves as the shared platform engineering environment for all projects in this repository.

This project functions as a platform engineering landing zone where shared infrastructure, security controls, compliance workflows, and Kubernetes patterns can be validated before being consumed by downstream projects.

It emulates the type of shared infrastructure environment commonly operated by platform 