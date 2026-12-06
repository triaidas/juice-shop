#!/usr/bin/env bash
# Markdown summary from a CycloneDX JSON SBOM.
# Usage: summary-sbom.sh sbom.cdx.json >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail
sbom="${1:-sbom.cdx.json}"

if [ ! -s "$sbom" ]; then
  echo "### ⚠️ SBOM: no SBOM found (\`$sbom\`)"
  echo
  echo "The SBOM step did not produce a file. Check the step log above; this summary step never fails the job."
  exit 0
fi

total=$(jq '[.components[]?] | length' "$sbom")
spec=$(jq -r '.specVersion // "?"' "$sbom")
subject=$(jq -r '.metadata.component.name // "?"' "$sbom")

echo "### 🧾 SBOM (CycloneDX ${spec}): ${total} components"
echo
echo "Subject: \`${subject}\`. Full SBOM: \`sbom\` artifact."
echo
echo "| Ecosystem (purl type) | Components |"
echo "|---|---:|"
jq -r '[.components[]? | (.purl // "pkg:unknown/") | ltrimstr("pkg:") | split("/")[0] | split("@")[0]]
  | group_by(.) | sort_by(-length)[] | "| \(.[0]) | \(length) |"' "$sbom"
echo
no_license=$(jq '[.components[]? | select((.licenses // []) | length == 0)] | length' "$sbom")
echo "Components without license information: **${no_license}**"
