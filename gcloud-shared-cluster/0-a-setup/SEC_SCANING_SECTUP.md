

Here is a complete, ready-to-use .github/workflows/security.yml workflow that covers all four requirements in parallel jobs.
It uses Checkov in advisory mode (soft_fail: true), Gitleaks for secret scanning, and GitHub CodeQL for Python and JavaScript/TypeScript SAST (which uploads findings directly to your repository's Security > Code scanning tab).

How Each Job Works

• Checkov (OpenTofu & Kubernetes): Configure bridgecrewio/checkov-action with framework: terraform,kubernetes (Checkov scans .tf and .tofu files with its Terraform framework) and soft_fail: true so it reports advice without failing your build. See the Checkov Quick Start for local setup and the Checkov GitHub Action for workflow options. [1] (https://github.com/bridgecrewio/checkov-action), [2] (https://github.com/marketplace/actions/checkov-github-action), [3] (https://oneuptime.com/blog/post/2026-03-20-checkov-policy-scanning-opentofu/view), [4] (https://www.checkov.io/1.Welcome/Quick%20Start.html)
yaml
- uses: bridgecrewio/checkov-action@v12
  with:
    directory: .
    framework: terraform,kubernetes
    soft_fail: true
Use code with caution.
• Secret Scanning (Gitleaks): Checkout full commit history using fetch-depth: 0, then invoke the Gitleaks Action (gitleaks/gitleaks-action@v3). Pass GITHUB_TOKEN (and GITLEAKS_LICENSE if scanning under a GitHub organization). [1] (https://github.com/gitleaks/gitleaks-action), [2] (https://github.com/gitleaks/gitleaks-action/blob/master/.github/workflows/example.yml)
yaml
- uses: actions/checkout@v6
  with:
    fetch-depth: 0
- uses: gitleaks/gitleaks-action@v3
Use code with caution.
• SAST for Python & JS/TS (CodeQL): Use GitHub CodeQL (github/codeql-action) with a build matrix targeting python and javascript-typescript. CodeQL covers both JavaScript and TypeScript under one analyzer and does not require a manual build step for either language. [1] (https://docs.github.com/code-security/code-scanning/introduction-to-code-scanning/about-code-scanning-with-codeql), [2] (https://docs.github.com/en/code-security/reference/code-scanning/codeql/codeql-queries/javascript-typescript-built-in-queries)
yaml
strategy:
  matrix:
    language: [python, javascript-typescript]
steps:
  - uses: github/codeql-action/init@v3
    with:
      languages: ${{ matrix.language }}
  - uses: github/codeql-action/analyze@v3
Use code with caution.

Important Setup Notes

• Repository permissions: Your workflow needs contents: read and security-events: write so CodeQL can upload alerts to the GitHub Security tab.
• Private repositories: CodeQL is free on public repositories, while private organization repositories require GitHub Code Security. If you are on a private repo without that license, swap the CodeQL job for Semgrep (semgrep/semgrep-action with --config auto), which supports Python, JavaScript, and TypeScript.
• Local Ubuntu 24.04 parity: You can run Checkov locally in WSL2 via pip install checkov followed by checkov -d . --framework terraform kubernetes --soft-fail. [1] (https://github.com/marketplace/actions/set-codeql-languages), [2] (https://docs.github.com/code-security/code-scanning/introduction-to-code-scanning/about-code-scanning-with-codeql), [3] (https://github.com/marketplace/actions/semgrep-x-semgrep-rules-manager), [4] (https://www.checkov.io/2.Basics/Hard%20and%20soft%20fail.html), [5] (https://www.youtube.com/watch?v=uuiU7cd7iY0&t=662), [6] (https://www.checkov.io/1.Welcome/Quick%20Start.html)
If you'd like me to adjust this setup, let me know:
• Whether this repository is public or private (and under a personal account or an organization)
• If your OpenTofu or Kubernetes files live in specific subdirectories (like infra/ or k8s/)
I can tailor the paths and license settings for you.


---
Because you are running under the cranoak organization with both public and private repositories, using open-source CLI runners (Checkov, Gitleaks CLI, and Semgrep CLI) inside GitHub Actions avoids per-seat licensing fees for private organization repos—since both gitleaks-action and GitHub CodeQL require paid licenses on private organization repositories.
Save the complete workflow below as .github/workflows/security.yml. It uses common paths (infra/tofu and k8s/) that you can adjust to match your repo layout.
yaml
name: Security Checks (IaC, Secrets, SAST)

on:
  push:
    branches: [ main, master ]
  pull_request:
    branches: [ main, master ]
  workflow_dispatch:

permissions:
  contents: read

jobs:
  # 1. Checkov for OpenTofu & Kubernetes (Advisory only - will not fail build)
  checkov-iac:
    name: Checkov (OpenTofu & K8s)
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Set up Python
        uses: actions/setup-python@v5
        with:
          python-version: '3.12'

      - name: Install Checkov
        run: pip install --quiet checkov

      - name: Scan OpenTofu (Advisory)
        run: checkov -d infra/tofu --framework terraform --soft-fail

      - name: Scan Kubernetes (Advisory)
        run: checkov -d k8s --framework kubernetes --soft-fail

  # 2. Secret Scanning (Gitleaks CLI - Free for public & private org repos)
  secret-scan:
    name: Gitleaks Secret Scan
    runs-on: ubuntu-latest
    steps:
      - name: Checkout full history
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Install Gitleaks
        run: |
          curl -sSfL https://githubusercontent.com | sudo sh -s -- -b /usr/local/bin

      - name: Scan commits and code
        run: gitleaks detect --source . --verbose --redact

  # 3. SAST for Python & JS/TS (Semgrep CLI - Free for public & private org repos)
  sast-scan:
    name: Semgrep SAST (Python & JS/TS)
    runs-on: ubuntu-latest
    container:
      image: semgrep/semgrep
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Run Semgrep SAST
        run: |
          semgrep scan \
            --config p/python \
            --config p/javascript \
            --config p/typescript \
            --config p/security-audit \
            --error
Use code with caution.

Key Organization & Licensing Details

• Why Gitleaks CLI instead of gitleaks-action: The official gitleaks-action requires a paid GITLEAKS_LICENSE secret when run inside a GitHub organization (cranoak). Installing the open-source Gitleaks binary directly in the runner gives you full secret scanning on both public and private repos at zero cost.
• Why Semgrep CLI instead of CodeQL: GitHub CodeQL is free on public repos, but requires a paid GitHub Code Security license for private organization repos. Running the open-source semgrep/semgrep container scans Python, JavaScript, and TypeScript across both public and private repos without license restrictions, and fails the job (--error) if vulnerabilities are found.
• Checkov paths (infra/tofu & k8s): If a repo doesn't contain one of those folders yet, or if you keep .tofu and .yaml files mixed across your repo, you can replace both Checkov steps with a single root scan:yaml
- name: Scan All IaC (Advisory)
  run: checkov -d . --framework terraform kubernetes --soft-fail
Use code with caution.
• Identical local testing in WSL2: Because this workflow uses standard CLI tools rather than proprietary GitHub Actions wrappers, you can run the exact same commands locally in Ubuntu 24.04 (checkov, gitleaks, and pip install semgrep && semgrep scan ...) before pushing.
If you'd like to expand or customize this for cranoak, let me know:
• If you want to store this as a reusable workflow in a central .github repository so all cranoak repos can inherit it
• Whether you want SARIF report uploads so findings appear directly inside GitHub's Security tab (on public repos or licensed private repos)


---
Running the open-source CLI workflow above already gives your public cranoak repos full, unrestricted security scanning for free, and you can also enable GitHub's built-in Secret Scanning + Push Protection on public repos at zero cost. You do not need to pay for GitHub Advanced Security unless you specifically want native CodeQL alerts inside the Security tab on your private repos.

1. Public Repos: Maximum Protection (Free)

For your public repositories where security is highest priority, combine the GitHub Actions workflow with GitHub's native server-side protections:
• Turn on GitHub Push Protection (Free on public repos). Go to your cranoak organization Settings > Code security and enable Secret scanning and Push protection for public repositories. GitHub will automatically block any git push containing AWS keys or partner tokens before the commit ever reaches the public internet.
• Note on the Gitleaks install URL. In the previous YAML snippet, make sure the install line uses the full raw GitHub URL so the runner downloads the binary cleanly:bash
curl -sSfL https://githubusercontent.com | sudo sh -s -- -b /usr/local/bin
Use code with caution.
• Optional CodeQL on Public Repos. Since CodeQL is completely free on public repos, you can run both Semgrep (for fast PR feedback) and GitHub's native CodeQL (for deep taint-tracking analysis in the Security tab) on public repos without paying anything.

2. Private Repos: Local WSL2 + Free Actions Minutes

• GitHub Actions Free Tier. Public repos get unlimited free Actions minutes. Private repos under a free organization get 2,000 free minutes/month, which easily covers lightweight CLI scans like Checkov, Gitleaks, and Semgrep—you only need to upgrade GitHub if you exceed 2,000 minutes/month on private repos or want paid GitHub Code Security features.
• All-in-One Local WSL2 Script. To run the exact same checks locally in Ubuntu 24.04 before pushing to private or public repos:bash
# Install tools once in WSL2 (requires gitleaks already installed)
pip install --user checkov semgrep

# Run all 4 checks locally from your repo root
checkov -d infra/tofu --framework terraform --soft-fail
checkov -d k8s --framework kubernetes --soft-fail
gitleaks detect --source . --verbose --redact
semgrep scan --config p/python --config p/javascript --config p/typescript --config p/security-audit --error
Use code with caution.
If you want to centralize this across all cranoak repos so you only maintain one file, let me know:
• If you'd like a reusable workflow template for cranoak/.github that any public or private repo can call in 5 lines
• If you want to add Dependabot (dependabot.yml) to automatically catch vulnerable Python/npm packages and GitHub Actions versions
