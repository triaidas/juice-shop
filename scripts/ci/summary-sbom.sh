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

pkgs='[.components[]? | select(.type != "file" and .type != "operating-system")]'
n_pkgs=$(jq "$pkgs | length" "$sbom")
n_files=$(jq '[.components[]? | select(.type == "file")] | length' "$sbom")
os=$(jq -r '[.components[]? | select(.type == "operating-system") | "\(.name) \(.version // "")"] | join(", ")' "$sbom")
spec=$(jq -r '.specVersion // "?"' "$sbom")
subject=$(jq -r '"\(.metadata.component.name // "?") @ \(.metadata.component.version // "?")"' "$sbom")

echo "### 🧾 SBOM (CycloneDX ${spec}): ${n_pkgs} packages"
echo
echo "- Subject: \`${subject}\`"
echo "- Operating system: ${os:-unknown}"
echo "- Files catalogued (with hashes): ${n_files}"
echo "- Full SBOM: \`sbom\` artifact"
echo
echo "| Ecosystem (purl type) | Packages |"
echo "|---|---:|"
jq -r "$pkgs"' | [.[] | (.purl // "pkg:no-purl/") | ltrimstr("pkg:") | split("/")[0] | split("@")[0]]
  | group_by(.) | sort_by(-length)[] | "| \(.[0]) | \(length) |"' "$sbom"
echo
no_license=$(jq "$pkgs"' | map(select((.licenses // []) | length == 0)) | length' "$sbom")
echo "Packages without license information: **${no_license}** of ${n_pkgs}"
