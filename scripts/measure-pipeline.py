#!/usr/bin/env python3
"""
Measure how much time each security check adds to the pipeline.

Fetches the last N successful runs of the workflow via the `gh` CLI and prints a
Markdown report: per-job and per-step medians, wall-clock (critical path),
total runner time, and the overhead compared to a build-only pipeline.

Usage:
  python3 scripts/measure-pipeline.py --repo triaidas/juice-shop --branch master --runs 5 \
      > docs/security-pipeline-timings.md
  python3 scripts/measure-pipeline.py --event pull_request --branch "" --runs 5   # PR runs (developer view)
  python3 scripts/measure-pipeline.py --from-dir /tmp/runs   # offline, from saved JSON

Only runs with exactly the same job/step structure as the newest run are compared,
so different workflow versions are never mixed.
"""
import argparse
import json
import os
import statistics
import subprocess
import sys
from datetime import datetime

# Steps that represent the security tools themselves (setup steps are reported separately)
TOOL_STEP_PREFIXES = ("Run ", "Full ", "GATE", "Generate SBOM", "Install gitleaks", "Start app", "Build", "Save image")


def ts(s):
    return datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None


def secs(a, b):
    a, b = ts(a), ts(b)
    return (b - a).total_seconds() if a and b else None


def gh_api(path):
    out = subprocess.run(["gh", "api", path], check=True, capture_output=True, text=True).stdout
    return json.loads(out)


def signature(run):
    return tuple(sorted((j["name"], s["name"]) for j in run["jobs"] for s in j.get("steps", [])))


def load_runs(args):
    if args.from_dir:
        runs = []
        for name in sorted(os.listdir(args.from_dir)):
            if name.endswith(".json"):
                with open(os.path.join(args.from_dir, name)) as f:
                    runs.append(json.load(f))
        runs.sort(key=lambda r: r.get("created_at", ""), reverse=True)
    else:
        query = "status=success&per_page=50"
        if args.branch:
            query += f"&branch={args.branch}"
        if args.event:
            query += f"&event={args.event}"
        listing = gh_api(f"repos/{args.repo}/actions/workflows/{args.workflow}/runs?{query}")
        runs = []
        for r in listing.get("workflow_runs", []):
            jobs = gh_api(f"repos/{args.repo}/actions/runs/{r['id']}/jobs?per_page=100")
            runs.append({"id": r["id"], "head_sha": r["head_sha"], "event": r["event"],
                         "branch": r.get("head_branch"), "created_at": r["created_at"], "jobs": jobs["jobs"]})
            same = [x for x in runs if signature(x) == signature(runs[0])]
            if len(same) >= args.runs:
                break
    if not runs:
        return [], 0
    ref = signature(runs[0])
    same = [r for r in runs if signature(r) == ref][: args.runs]
    return same, len(runs) - len(same)


def med(xs):
    xs = [x for x in xs if x is not None]
    return (statistics.median(xs), min(xs), max(xs)) if xs else (None, None, None)


def fmt(x):
    return "–" if x is None else f"{x:.0f}"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--repo", default="triaidas/juice-shop")
    p.add_argument("--workflow", default="security.yml")
    p.add_argument("--branch", default="master", help='"" = all branches')
    p.add_argument("--event", default="", help="e.g. push or pull_request")
    p.add_argument("--runs", type=int, default=5)
    p.add_argument("--from-dir")
    p.add_argument("--build-job", default="Build image")
    args = p.parse_args()

    runs, skipped = load_runs(args)
    if not runs:
        sys.exit("No successful runs found.")

    job_times, step_times, walls, totals, queues = {}, {}, [], [], []
    for r in runs:
        jobs = [j for j in r["jobs"] if j.get("started_at") and j.get("completed_at")]
        for j in jobs:
            job_times.setdefault(j["name"], []).append(secs(j["started_at"], j["completed_at"]))
            for s in j.get("steps", []):
                if s["name"].startswith(TOOL_STEP_PREFIXES):
                    step_times.setdefault((j["name"], s["name"]), []).append(
                        secs(s.get("started_at"), s.get("completed_at")))
        start = min(ts(j["started_at"]) for j in jobs)
        end = max(ts(j["completed_at"]) for j in jobs)
        walls.append((end - start).total_seconds())
        totals.append(sum(secs(j["started_at"], j["completed_at"]) for j in jobs))
        if r.get("created_at"):
            queues.append((start - ts(r["created_at"])).total_seconds())

    wall = med(walls)
    build = med(job_times.get(args.build_job, []))
    total = med(totals)

    print(f"# Security pipeline: time measurement\n")
    scope = f"branch `{args.branch}`" if args.branch else "all branches"
    if args.event:
        scope += f", event `{args.event}`"
    print(f"Source: {len(runs)} successful `{args.workflow}` runs ({scope}) with identical job/step structure "
          f"(run IDs: {', '.join(str(r['id']) for r in runs)}). "
          f"{skipped} run(s) with a different workflow version were excluded. Values in seconds: median (min–max).\n")

    print("## Headline\n")
    print("| Metric | Median | Min | Max |")
    print("|---|---:|---:|---:|")
    print(f"| Wall-clock (first job start → last job end) | {fmt(wall[0])} | {fmt(wall[1])} | {fmt(wall[2])} |")
    print(f"| Build-only pipeline (`{args.build_job}` job) | {fmt(build[0])} | {fmt(build[1])} | {fmt(build[2])} |")
    if wall[0] is not None and build[0] is not None:
        print(f"| **Added by security checks (wall-clock − build)** | **{fmt(wall[0] - build[0])}** | | |")
    print(f"| Total runner time (sum of all jobs, = cost) | {fmt(total[0])} | {fmt(total[1])} | {fmt(total[2])} |")
    if queues:
        q = med(queues)
        print(f"| Queue time before first job | {fmt(q[0])} | {fmt(q[1])} | {fmt(q[2])} |")
    print()

    print("## Per job (jobs run in parallel; the critical path is build → slowest image job)\n")
    print("| Job | Median | Min | Max |")
    print("|---|---:|---:|---:|")
    for name, xs in sorted(job_times.items(), key=lambda kv: -(med(kv[1])[0] or 0)):
        m = med(xs)
        print(f"| {name} | {fmt(m[0])} | {fmt(m[1])} | {fmt(m[2])} |")
    print()

    print("## Per tool step (what the scanner itself costs, without checkout/upload)\n")
    print("| Job | Step | Median | Min | Max |")
    print("|---|---|---:|---:|---:|")
    for (job, step), xs in sorted(step_times.items(), key=lambda kv: (kv[0][0], -(med(kv[1])[0] or 0))):
        m = med(xs)
        print(f"| {job} | {step} | {fmt(m[0])} | {fmt(m[1])} | {fmt(m[2])} |")


if __name__ == "__main__":
    main()
