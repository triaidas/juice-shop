# Security pipeline: time measurement

Source: last 5 successful `security.yml` runs on `master` (run IDs: 47773338098, 47769903754, 47686943375, 47663210001, 47660346854). Values in seconds: median (min–max).

## Headline

| Metric | Median | Min | Max |
|---|---:|---:|---:|
| Wall-clock (first job start → last job end) | 216 | 58 | 315 |
| Build-only pipeline (`Build image` job) | 143 | 121 | 226 |
| **Added by security checks (wall-clock − build)** | **73** | | |
| Total runner time (sum of all jobs, = cost) | 382 | 105 | 481 |
| Queue time before first job | 2 | 2 | 3 |

## Per job (jobs run in parallel; the critical path is build → slowest image job)

| Job | Median | Min | Max |
|---|---:|---:|---:|
| Build image | 143 | 121 | 226 |
| DAST (ZAP baseline) | 92 | 87 | 92 |
| SAST (Semgrep) | 61 | 53 | 69 |
| Container scan (Trivy image) | 36 | 29 | 45 |
| SCA + IaC (Trivy fs) | 34 | 28 | 39 |
| Secret scan (gitleaks) | 20 | 19 | 22 |
| SBOM (Syft, CycloneDX) | 18 | 15 | 23 |

## Per tool step (what the scanner itself costs, without checkout/upload)

| Job | Step | Median | Min | Max |
|---|---|---:|---:|---:|
| Build image | Build | 132 | 112 | 214 |
| Build image | Run actions/upload-artifact@v7 | 4 | 4 | 5 |
| Build image | Save image as tar | 2 | 2 | 2 |
| Build image | Run actions/checkout@v6 | 1 | 1 | 2 |
| Container scan (Trivy image) | Run Trivy image (WARN mode) | 21 | 14 | 22 |
| Container scan (Trivy image) | Run Trivy image (REPORT only) | 13 | 13 | 13 |
| Container scan (Trivy image) | Run github/codeql-action/upload-sarif@v4 | 8 | 7 | 8 |
| Container scan (Trivy image) | Run actions/download-artifact@v8 | 4 | 2 | 5 |
| Container scan (Trivy image) | Run actions/checkout@v6 | 2 | 1 | 2 |
| Container scan (Trivy image) | Run actions/upload-artifact@v7 | 1 | 1 | 2 |
| Container scan (Trivy image) | GATE: no new fixable CRITICAL/HIGH (image) | 0 | 0 | 0 |
| DAST (ZAP baseline) | Run ZAP baseline (WARN mode) | 73 | 70 | 76 |
| DAST (ZAP baseline) | Start app (isolated network, localhost only) | 9 | 9 | 10 |
| DAST (ZAP baseline) | Run actions/checkout@v6 | 2 | 1 | 2 |
| DAST (ZAP baseline) | Run actions/download-artifact@v8 | 2 | 2 | 3 |
| DAST (ZAP baseline) | Run actions/upload-artifact@v7 | 1 | 1 | 1 |
| SAST (Semgrep) | Full scan (REPORT only) | 47 | 42 | 52 |
| SAST (Semgrep) | Run Semgrep (WARN mode) | 44 | 39 | 49 |
| SAST (Semgrep) | Run github/codeql-action/upload-sarif@v4 | 7 | 7 | 8 |
| SAST (Semgrep) | Run actions/checkout@v6 | 1 | 1 | 6 |
| SAST (Semgrep) | Run actions/upload-artifact@v7 | 1 | 1 | 2 |
| SAST (Semgrep) | GATE: no new ERROR findings in this PR | 0 | 0 | 0 |
| SBOM (Syft, CycloneDX) | Generate SBOM | 9 | 8 | 9 |
| SBOM (Syft, CycloneDX) | Run actions/download-artifact@v8 | 3 | 2 | 6 |
| SBOM (Syft, CycloneDX) | Run actions/checkout@v6 | 2 | 1 | 2 |
| SBOM (Syft, CycloneDX) | Run actions/upload-artifact@v7 | 1 | 0 | 2 |
| SCA + IaC (Trivy fs) | Run Trivy fs (REPORT only) | 18 | 18 | 18 |
| SCA + IaC (Trivy fs) | Run Trivy fs (WARN mode) | 17 | 14 | 23 |
| SCA + IaC (Trivy fs) | Run github/codeql-action/upload-sarif@v4 | 8 | 7 | 8 |
| SCA + IaC (Trivy fs) | Run actions/checkout@v6 | 1 | 1 | 4 |
| SCA + IaC (Trivy fs) | Run actions/upload-artifact@v7 | 1 | 1 | 2 |
| SCA + IaC (Trivy fs) | GATE: no new fixable CRITICAL/HIGH (fs + IaC) | 1 | 1 | 1 |
| Secret scan (gitleaks) | Full history scan (REPORT only) | 10 | 9 | 10 |
| Secret scan (gitleaks) | Run gitleaks (WARN mode) | 7 | 7 | 9 |
| Secret scan (gitleaks) | Run actions/checkout@v6 | 6 | 5 | 8 |
| Secret scan (gitleaks) | Install gitleaks (pinned + checksum) | 1 | 0 | 1 |
| Secret scan (gitleaks) | Run actions/upload-artifact@v7 | 1 | 1 | 2 |
| Secret scan (gitleaks) | GATE: no new secrets in this change | 0 | 0 | 0 |
