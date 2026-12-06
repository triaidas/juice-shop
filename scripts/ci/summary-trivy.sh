#!/usr/bin/env bash
# Developer-friendly Markdown summary from a Trivy JSON report (fs, config or image).
# Usage: summary-trivy.sh trivy-fs.json "Trivy fs" >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail
report="${1:-trivy.json}"
title="${2:-Trivy}"
mode="${MODE:-warn}"

vulns='[.Results[]? | .Target as $t | .Vulnerabilities[]? | . + {Target: $t}]'
miscs='[.Results[]? | .Target as $t | .Misconfigurations[]? | select(.Status == "FAIL") | . + {Target: $t}]'

v_total=$(jq "$vulns | length" "$report")
m_total=$(jq "$miscs | length" "$report")

echo "### 📦 ${title}: ${v_total} vulnerabilities, ${m_total} misconfigurations (${mode} mode)"
echo
echo "| Severity | Vulnerabilities | Fix available | Misconfigurations |"
echo "|---|---:|---:|---:|"
for s in CRITICAL HIGH MEDIUM LOW UNKNOWN; do
  v=$(jq --arg s "$s" "$vulns | map(select(.Severity == \$s)) | length" "$report")
  f=$(jq --arg s "$s" "$vulns | map(select(.Severity == \$s and (.FixedVersion // \"\") != \"\")) | length" "$report")
  m=$(jq --arg s "$s" "$miscs | map(select(.Severity == \$s)) | length" "$report")
  echo "| ${s} | ${v} | ${f} | ${m} |"
done
echo

crit_high=$(jq "$vulns | map(select(.Severity == \"CRITICAL\" or .Severity == \"HIGH\")) | length" "$report")
if [ "$crit_high" -gt 0 ]; then
  echo "#### Look at these first: CRITICAL/HIGH vulnerabilities (${crit_high}, max. 25 listed)"
  echo
  echo "| Severity | Package | Installed | Fixed in | ID | Where |"
  echo "|---|---|---|---|---|---|"
  jq -r "$vulns"' | map(select(.Severity == "CRITICAL" or .Severity == "HIGH"))
    | sort_by(if .Severity == "CRITICAL" then 0 else 1 end, .PkgName) | .[:25][]
    | "| \(.Severity) | `\(.PkgName)` | \(.InstalledVersion) | \(if (.FixedVersion // "") == "" then "–" else .FixedVersion end) | \(.VulnerabilityID) | `\(.Target)` |"' "$report"
  echo
fi

if [ "$m_total" -gt 0 ]; then
  echo "<details><summary>Misconfigurations (max. 25 listed)</summary>"
  echo
  echo "| Severity | ID | Title | File |"
  echo "|---|---|---|---|"
  jq -r "$miscs"' | sort_by(if .Severity == "CRITICAL" then 0 elif .Severity == "HIGH" then 1 else 2 end) | .[:25][]
    | "| \(.Severity) | \(.AVDID // .ID) | \(.Title | gsub("[|]"; "/")) | `\(.Target)` |"' "$report"
  echo
  echo "</details>"
fi