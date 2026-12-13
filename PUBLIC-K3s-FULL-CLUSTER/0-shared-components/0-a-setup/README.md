# Security Scanning Setup

Automated security scanning for the `cranoak` GitHub org, using free/
open-source CLI tools so it works the same on public repos (like the
planned public `PUBLIC-K3s-FULL-CLUSTER`) and private org repos without
paid per-seat licensing. Two workflows, three scanning layers, plus two
optional native GitHub protections.

> **Status**: documented here, not yet created as actual
> `.github/workflows/*.yml` files in this repo. Commands and tool
> versions below are a starting point - validate installs/CLI flags
> before relying on them in CI.

## What gets scanned

| Layer                          | Tool            | Scope                                             | Where            |
| :------------------------------ | :--------------- | :------------------------------------------------- | :---------------- |
| Infrastructure as Code          | [Checkov](https://www.checkov.io/)         | OpenTofu/Terraform + Kubernetes manifest misconfigurations | `security.yml`   |
| Secrets                        | [Gitleaks](https://github.com/gitleaks/gitleaks)        | Hardcoded credentials, tokens, keys in git history | `security.yml`   |
| SAST                            | [Semgrep](https://semgrep.dev/)         | Python + JavaScript/TypeScript source              | `security.yml`   |
| Container image                | [Trivy](https://aquasecurity.github.io/trivy/)           | Dockerfile misconfigurations + OS/Python package CVEs | `container-security.yml` |

## 1. IaC, secrets, and SAST - `.github/workflows/security.yml`

```yaml
name: Security Checks (IaC, Secrets, SAST)

on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
  workflow_dispatch:

permissions:
  contents: read

jobs:
  # IaC misconfigurations (OpenTofu/Terraform + Kubernetes) - advisory only
  checkov-iac:
    name: Checkov (OpenTofu & K8s)
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"

      - name: Install Checkov
        run: pip install --quiet checkov

      - name: Scan (advisory - soft-fail)
        run: checkov -d . --framework terraform kubernetes --soft-fail

  # Secret scanning - CLI install, not gitleaks-action (avoids the
  # GITLEAKS_LICENSE requirement for use inside a GitHub organization)
  secret-scan:
    name: Gitleaks Secret Scan
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Install Gitleaks
        run: |
          GITLEAKS_VERSION="8.21.2"
          curl -sSL "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" \
            | sudo tar -xz -C /usr/local/bin gitleaks

      - name: Scan commits and code
        run: gitleaks detect --source . --verbose --redact

  # SAST - Semgrep CLI, not CodeQL (CodeQL is free on public repos but
  # requires a paid GitHub Code Security license on private org repos)
  sast-scan:
    name: Semgrep SAST (Python & JS/TS)
    runs-on: ubuntu-latest
    container:
      image: semgrep/semgrep
    steps:
      - uses: actions/checkout@v4

      - name: Run Semgrep SAST
        run: |
          semgrep scan \
            --config p/python \
            --config p/javascript \
            --config p/typescript \
            --config p/security-audit \
            --error
```

!!! note "Why CLI tools, not the official Actions"
    `gitleaks/gitleaks-action` and GitHub CodeQL are free on **public**
    repos, but both require a paid license/subscription to run inside a
    GitHub **organization**'s **private** repos. Installing the
    open-source `gitleaks` binary and running the `semgrep/semgrep`
    container directly avoids that restriction entirely, so the same
    workflow works unmodified on every `cranoak` repo regardless of
    visibility.

!!! warning "Scan scope for this repo"
    `checkov -d .` scans the whole repo, which currently includes large
    vendored/third-party trees (`static-site/.venv`,
    `2-public-vllm-demo-project/.../ansible/collections/`) that aren't
    this org's own IaC. Add `--skip-path` entries for those before
    relying on the findings, or scope `-d` to just
    `PUBLIC-K3s-FULL-CLUSTER` once this workflow actually gets created.

## 2. FastAPI container build and scan - `.github/workflows/container-security.yml`

For the planned FastAPI demo app (see the ROADMAP in
[gcloud-shared-cluster.md](../gcloud-shared-cluster.md)) - build the image
locally in the runner, scan it with Trivy, and only push to the registry
if no critical vulnerabilities are found. Not yet applicable until that
app's Dockerfile exists; kept here so the pattern is ready when it does.

```yaml
name: Build & Scan FastAPI Container

on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]

env:
  REGISTRY: ghcr.io
  IMAGE_NAME: ${{ github.repository }}

jobs:
  build-and-scan:
    name: Build & Trivy Scan
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write # needed to push to GitHub Container Registry (ghcr.io)

    steps:
      - uses: actions/checkout@v4

      - uses: docker/setup-buildx-action@v3

      # 1. Scan the Dockerfile itself for misconfigurations (e.g. running as root)
      - name: Scan Dockerfile (misconfigurations)
        uses: aquasecurity/trivy-action@0.28.0
        with:
          scan-type: "config"
          scan-ref: "."
          severity: "CRITICAL,HIGH"
          exit-code: "0" # advisory - change to "1" to fail the build on Dockerfile issues

      # 2. Build the image locally, without pushing yet
      - name: Build FastAPI Docker image
        uses: docker/build-push-action@v6
        with:
          context: .
          file: ./Dockerfile
          load: true
          tags: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
          cache-from: type=gha
          cache-to: type=gha,mode=max

      # 3. Scan the built image (OS packages + Python deps: fastapi, uvicorn, pydantic, ...)
      - name: Scan built image with Trivy
        uses: aquasecurity/trivy-action@0.28.0
        with:
          image-ref: "${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}"
          format: "table"
          exit-code: "1" # fails the build on HIGH/CRITICAL CVEs
          ignore-unfixed: true
          vuln-type: "os,library"
          severity: "CRITICAL,HIGH"

      # 4. Only log in and push once the scan above has passed, and only on main
      - name: Log in to GitHub Container Registry
        if: github.event_name == 'push' && github.ref == 'refs/heads/main'
        uses: docker/login-action@v3
        with:
          registry: ${{ env.REGISTRY }}
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      - name: Push verified FastAPI image
        if: github.event_name == 'push' && github.ref == 'refs/heads/main'
        uses: docker/build-push-action@v6
        with:
          context: .
          file: ./Dockerfile
          push: true
          tags: |
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:latest
          cache-from: type=gha
```

### Dockerfile checklist (to pass Trivy's config scan cleanly)

- Pinned, slim base image (`python:3.12-slim`, not `python:latest`).
- A non-root `USER appuser` before running `uvicorn`/`fastapi run`.
- `pip install --no-cache-dir` to keep image layers small.

## Optional: native GitHub protections (free on public repos)

In the `cranoak` org's **Settings > Code security**, enable **Secret
scanning** and **Push protection** for public repositories - this blocks
a `git push` containing a recognized credential pattern (AWS keys,
partner tokens, etc.) before it ever reaches the public internet, as a
backstop in front of the Gitleaks job above.

## Local validation (before relying on any of this in CI)

```bash
pip install --user checkov semgrep

checkov -d . --framework terraform kubernetes --soft-fail
gitleaks detect --source . --verbose --redact
semgrep scan --config p/python --config p/javascript --config p/typescript --config p/security-audit --error
```

## Open items to confirm before enabling

- [ ] Gitleaks version/download URL above (`8.21.2`) - pin to whatever's
      current and confirm the release asset name matches
      (`gitleaks_<version>_linux_x64.tar.gz`).
- [ ] `aquasecurity/trivy-action@0.28.0` - confirm against the latest
      released tag.
- [ ] Decide actual IaC scan scope (`--skip-path` or a narrower `-d`) so
      Checkov findings aren't drowned out by vendored third-party code.
- [ ] The FastAPI workflow assumes `./Dockerfile` at repo root - adjust
      once that app's actual location/name is decided.
- [ ] `gitleaks-action`/CodeQL licensing claims for private org repos -
      confirm against current GitHub/Gitleaks pricing for this org's tier
      before deciding CLI-vs-Action is still the right trade-off.
