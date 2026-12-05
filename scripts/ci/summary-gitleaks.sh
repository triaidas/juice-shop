#!/usr/bin/env bash
# Developer-friendly Markdown summary from a gitleaks JSON report.
# Usage: summary-gitleaks.sh gitleaks.json >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail
report="${1:-gitleaks.json}"
mode="${MODE:-warn}"

total=$(jq 'length' "$report")
files_total=$(jq -r '.[].File' "$report" | sort -u | wc -l)
# Which affected files still exist in the current tree? (the rest only lives in git history)
files_present=$(jq -r '.[].File' "$report" | sort -u \
  | while IFS= read -r f; do if [ -f "$f" ]; then echo "$f"; fi; done | wc -l)

echo "### 🔑 gitleaks: ${total} findings (${mode} mode)"
echo
echo "Affected files: **${files_total}**, still present in the current code: **${files_present}** (the rest exists only in git history)."
echo
echo "| Rule | Count |"
echo "|---|---:|"
jq -r 'group_by(.RuleID) | sort_by(-length)[] | "| `\(.[0].RuleID)` | \(length) |"' "$report"
echo
echo "<details><summary>Top 15 files</summary>"
echo
echo "| File | Count | Still present? |"
echo "|---|---:|:---:|"
jq -r 'group_by(.File) | sort_by(-length) | .[:15][] | "\(.[0].File)\t\(length)"' "$report" \
  | while IFS=$'\t' read -r f n; do
      if [ -f "$f" ]; then p="yes"; else p="history only"; fi
      echo "| \`$f\` | $n | $p |"
    done
echo
echo "</details>"
echo
echo "Secret values are redacted. Full report: \`gitleaks-report\` artifact."
