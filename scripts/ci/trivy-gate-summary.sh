#!/usr/bin/env bash
# Summary for a Trivy GATE run (only findings that are NOT in the baseline remain).
# Usage: trivy-gate-summary.sh trivy-fs-gate.json "SCA + IaC" >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail
report="${1:-trivy-gate.json}"
title="${2:-Trivy}"

if [ ! -s "$report" ]; then
  echo "### ⚠️ ${title} gate: no gate report (\`$report\`). Check the gate step log."
  exit 0
fi

v=$(jq '[.Results[]? | .Vulnerabilities[]?] | length' "$report")
m=$(jq '[.Results[]? | .Misconfigurations[]? | select(.Status == "FAIL")] | length' "$report")

echo "### 🚦 ${title} gate: ${v} new fixable CRITICAL/HIGH vulnerabilities, ${m} new CRITICAL/HIGH misconfigurations"
if [ "$v" -gt 0 ] || [ "$m" -gt 0 ]; then
  echo
  echo "**Blocked.** Upgrade to the *Fixed in* version (or fix the config)."
  echo "If the risk must be accepted, add an entry to \`.trivyignore.yaml\` with a \`statement\` and an \`expired_at\` date; it is reviewed in this PR."
  echo
  if [ "$v" -gt 0 ]; then
    echo "| Severity | Package | Installed | Fixed in | ID | Where |"
    echo "|---|---|---|---|---|---|"
    jq -r '.Results[]? | .Target as $t | .Vulnerabilities[]?
      | "| \(.Severity) | `\(.PkgName)` | \(.InstalledVersion) | \(.FixedVersion) | \(.VulnerabilityID) | `\($t)` |"' "$report"
    echo
  fi
  if [ "$m" -gt 0 ]; then
    echo "| Severity | ID | Title | File |"
    echo "|---|---|---|---|"
    jq -r '.Results[]? | .Target as $t | .Misconfigurations[]? | select(.Status == "FAIL")
      | "| \(.Severity) | \(.AVDID // .ID) | \(.Title | gsub("[|]"; "/")) | `\($t)` |"' "$report"
  fi
fi
