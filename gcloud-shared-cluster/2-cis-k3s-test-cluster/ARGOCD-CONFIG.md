# Argo CD GitHub App Authentication Setup

## Overview

This document captures the configuration used to connect Argo CD to GitHub using a GitHub App.

---

## Architecture

```text
GitHub Organization (cranoak)
        |
        v
GitHub App (argocd-gcloud)
        |
        v
Git Repository
        |
        v
Argo CD
        |
        v
K3s Cluster
```

---

## Objectives

- [x] Create GitHub App at organization level
- [x] Generate GitHub App private key
- [x] Install GitHub App
- [x] Grant repository access
- [x] Configure Argo CD repository connection
- [ ] Validate repository sync
- [ ] Deploy bootstrap applications
- [ ] Deploy Cloudflared
- [ ] Configure public Argo CD access

---

# GitHub App Configuration

## General

| Setting             | Value                               |
| ------------------- | ----------------------------------- |
| GitHub App Name     | `argocd-gcloud`                     |
| Organization        | `cranoak`                           |
| Homepage URL        | `https://argocd-gcloud.cranoak.org` |
| Installation Target | Only on this account                |
| Webhook Enabled     | No                                  |

---

## Authentication Settings

| Setting                   | Value    |
| ------------------------- | -------- |
| Redirect URI              | Blank    |
| OAuth During Installation | Disabled |
| Device Flow               | Disabled |
| Setup URL                 | Blank    |
| Redirect on Update        | Disabled |

---

## Webhook Settings

Current environment uses local port forwarding.

Argo CD is not publicly accessible.

```bash
kubectl --kubeconfig ~/.kube/gcp-k3s-config \
  -n argocd \
  port-forward \
  --address 127.0.0.1 \
  svc/argocd-server \
  8082:80
```

### Result

GitHub cannot reach:

```text
https://127.0.0.1:8082
```

Therefore:

| Setting        | Value |
| -------------- | ----- |
| Webhook Active | No    |
| Webhook URL    | Blank |
| Secret         | Blank |

---

## Repository Permissions

### Required

| Permission | Access                         |
| ---------- | ------------------------------ |
| Metadata   | Read-only (required by GitHub) |
| Contents   | Read-only                      |

### Not Required

All remaining repository permissions remain:

```text
No access
```

Examples:

- Actions
- Administration
- Checks
- Deployments
- Issues
- Packages
- Pull Requests
- Secrets
- Variables
- Webhooks
- Workflows

---

## Organization Permissions

| Permission                   | Access    |
| ---------------------------- | --------- |
| All Organization Permissions | No access |

---

## Account Permissions

| Permission              | Access    |
| ----------------------- | --------- |
| All Account Permissions | No access |

---

# Private Key

## Generate Key Pair

Navigation:

```text
Settings
  -> GitHub Apps
      -> argocd-gcloud
          -> Credentials
   