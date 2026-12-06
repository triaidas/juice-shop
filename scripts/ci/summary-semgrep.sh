#!/usr/bin/env bash
# Developer-friendly Markdown summary from a Semgrep SARIF report.
# Usage: summary-semgrep.sh semgrep.sarif >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail
sarif="${1:-semgrep.sarif}"
mode="${MODE:-warn}"

# In Semgrep SARIF the severity sits on the rule definition; results only reference it by ruleId.
PREFIX='(.runs[0].tool.driver.rules | map({(.id): (.defaultConfiguration.level // "warning")}) | add // {}) as $lvl
        | .runs[0] as $r | '

total=$(jq '.runs[0].results | length' "$sarif")
errors=$(jq "$PREFIX"'[$r.results[] | select($lvl[.ruleId] == "error")] | length' "$sarif")

echo "### 🔍 Semgrep: ${total} findings (${mode} mode)"
echo
echo "| Severity | Count |"
echo "|---|---:|"
jq -r "$PREFIX"'[$r.results[] | $lvl[.ruleId] // "unknown"] | group_by(.) | sort_by(-length)[]
  | "| \(.[0]) | \(length) |"' "$sarif"
echo
echo "#### Top rules"
echo
echo "| Rule | Severity | Count |"
echo "|---|---|---:|"
jq -r "$PREFIX"'[$r.results[] | {rule: (.ruleId | split(".") | last), lvl: ($lvl[.ruleId] // "unknown")}]
  | group_by(.rule) | sort_by(-length) | .[:10][]
  | "| `\(.[0].rule)` | \(.[0].lvl) | \(length) |"' "$sarif"
echo
echo "#### Look at these first: error findings (${errors}, max. 30 listed)"
echo
echo "| Rule | Location | Message |"
echo "|---|---|---|"
jq -r "$PREFIX"'[$r.results[] | select($lvl[.ruleId] == "error")] | .[:30][]
  | "| `\(.ruleId | split(".") | last)` | `\(.locations[0].physicalLocation.artifactLocation.uri):\(.locations[0].physicalLocation.region.startLine)` | \(.message.text | split("\n")[0] | gsub("[|]"; "/") | .[0:140]) |"' "$sarif"
echo
if [ -n "${GITHUB_REPOSITORY:-}" ]; then
  echo "All findings with code context: ${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY}/security/code-scanning"
fi
