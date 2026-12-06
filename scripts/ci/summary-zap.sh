#!/usr/bin/env bash
# Markdown summary from a ZAP JSON report (zap-baseline.py -J).
# Usage: summary-zap.sh zap/zap.json >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail
report="${1:-zap.json}"
mode="${MODE:-warn}"

if [ ! -s "$report" ]; then
  echo "### ⚠️ ZAP: no report found (\`$report\`)"
  echo
  echo "The scan step did not produce a report. Check the scan step log above; this summary step never fails the job."
  exit 0
fi

alerts='[.site[]? | .["@name"] as $site | .alerts[]? | . + {site: $site}]'
total=$(jq "$alerts | length" "$report")
target=$(jq -r '[.site[]?["@name"]] | join(", ")' "$report")

echo "### 🌐 ZAP baseline (passive DAST): ${total} alert types (${mode} mode)"
echo
echo "Target: \`${target}\` (isolated CI network, never exposed to the internet)"
echo
echo "| Risk | Alert types | Instances |"
echo "|---|---:|---:|"
for r in 3:High 2:Medium 1:Low 0:Informational; do
  code=${r%%:*}; name=${r#*:}
  n=$(jq --arg c "$code" "$alerts | map(select(.riskcode == \$c)) | length" "$report")
  i=$(jq --arg c "$code" "$alerts | map(select(.riskcode == \$c) | (.count // \"0\" | tonumber)) | add // 0" "$report")
  echo "| ${name} | ${n} | ${i} |"
done
echo
echo "#### Alerts (highest risk first)"
echo
echo "| Risk | Confidence | Alert | CWE | Instances | Example URL |"
echo "|---|---|---|---|---:|---|"
jq -r "$alerts"' | sort_by(-(.riskcode | tonumber), .name) | .[:30][]
  | "| \(.riskdesc | split(" (")[0]) | \({"0":"False positive","1":"Low","2":"Medium","3":"High","4":"Confirmed"}[.confidence // ""] // "?") | \(.name | gsub("[|]"; "/")) (\(.pluginid)) | \(if (.cweid // "-1") == "-1" then "–" else "CWE-\(.cweid)" end) | \(.count // "?") | `\(.instances[0].uri // "-")` |"' "$report"
echo
echo "Full HTML report: \`zap-report\` artifact."
