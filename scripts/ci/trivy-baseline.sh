#!/usr/bin/env bash
# Generates .trivyignore.yaml from existing Trivy JSON reports: a documented,
# time-limited risk acceptance for the findings that exist TODAY, so the gate
# only blocks NEW CRITICAL/HIGH findings.
# Scope = exactly what the gate checks: CRITICAL/HIGH vulnerabilities WITH a fix,
# and CRITICAL/HIGH misconfigurations.
# Usage: trivy-baseline.sh <days-valid> report1.json [report2.json ...] > .trivyignore.yaml
set -euo pipefail
days="$1"; shift
[ "$#" -gt 0 ] || { echo "usage: $0 <days> report.json [...]" >&2; exit 2; }
for f in "$@"; do
  # fail loudly BEFORE writing anything: a half-written baseline is worse than none
  [ -s "$f" ] || { echo "ERROR: report not found or empty: $f" >&2; exit 2; }
  jq -e '.Results' "$f" >/dev/null || { echo "ERROR: not a Trivy JSON report: $f" >&2; exit 2; }
done
today=$(date -u +%F)
expires=$(date -u -d "+${days} days" +%F)

echo "# Trivy baseline generated ${today} from: $*"
echo "# Pre-existing findings, accepted until ${expires} and tracked in the remediation backlog."
echo "# Do NOT add entries by hand without a statement and an expired_at date."
echo "# When an entry expires, the gate fails again and forces a re-review."
echo

jq -s -r --arg today "$today" --arg exp "$expires" '
  [ .[] | .Results[]? | .Vulnerabilities[]?
    | select((.Severity == "CRITICAL" or .Severity == "HIGH") and ((.FixedVersion // "") != ""))
    | {id: .VulnerabilityID, pkg: "\(.PkgName)@\(.InstalledVersion)", sev: .Severity} ]
  | group_by(.id)
  | if length == 0 then "vulnerabilities: []" else
    "vulnerabilities:",
    ( .[] | "  - id: \(.[0].id)",
            "    statement: \"Baseline \($today): pre-existing \(.[0].sev) in \([.[].pkg] | unique | join(", ")). Remediation tracked in backlog.\"",
            "    expired_at: \($exp)" )
    end
' "$@"

echo

jq -s -r --arg today "$today" --arg exp "$expires" '
  [ .[] | .Results[]? | .Target as $t | .Misconfigurations[]?
    | select(.Status == "FAIL" and (.Severity == "CRITICAL" or .Severity == "HIGH"))
    | {id: (.AVDID // .ID), path: $t, sev: .Severity, title: .Title} ]
  | group_by(.id)
  | if length == 0 then "misconfigurations: []" else
    "misconfigurations:",
    ( .[] | "  - id: \(.[0].id)",
            "    paths:",
            ( [.[].path] | unique | .[] | "      - \"\(.)\"" ),
            "    statement: \"Baseline \($today): pre-existing \(.[0].sev) (\(.[0].title | gsub("\""; ""))). Remediation tracked in backlog.\"",
            "    expired_at: \($exp)" )
    end
' "$@"
