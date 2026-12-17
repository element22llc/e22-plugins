#!/usr/bin/env python3
"""A suite's score history: one JSON line per full sweep in its `ledger.jsonl`.

`results/` stays gitignored - a full sweep is ~1.4 MB, carries local paths, and
`evals/` ships with every plugin install - so the trend is distilled here from
each sweep's `aggregate-result.json`. Run from the repo root::

    uv run python plugins/steer/evals/ledger.py                # print the trend
    uv run python plugins/steer/evals/ledger.py add --latest   # record the newest run
    uv run python plugins/steer/evals/ledger.py add results/<ts> ...
    uv run python plugins/steer/evals/ledger.py --suite e2e add --latest

The routing suite (the default) records to `ledger.jsonl` here, the end-to-end
suite to `e2e/ledger.jsonl`. An e2e sweep has no baseline arm, so its rows carry
no `ceiling` or `meanDelta`.

Read `meanDelta` against `ceiling`, not against 1.0: a negative case (one whose
`routed` grader pins `max: 0`) scores level in both arms by construction, so the
best possible meanDelta is the share of positive cases.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

EVALS = Path(__file__).resolve().parent
RESULTS = EVALS / "results"
SUITES = {"routing": EVALS, "e2e": EVALS / "e2e"}
LEDGER = EVALS / "ledger.jsonl"


def ledger_path(suite: str = "routing") -> Path:
    return LEDGER if suite == "routing" else SUITES[suite] / "ledger.jsonl"


def suite_size(suite: str = "routing") -> int:
    return sum(1 for p in SUITES[suite].iterdir() if (p / "case.yaml").is_file())


def entry(agg: dict, suite: str = "routing") -> dict:
    cases = agg["cases"]
    negatives = sum(
        1 for c in cases if any(g.get("config", {}).get("max") == 0 for g in c["graders"])
    )
    run = agg["suite"]
    delta = (
        {
            "ceiling": round((len(cases) - negatives) / len(cases), 3),
            "meanDelta": round(agg["aggregates"]["meanDelta"], 3),
        }
        if suite == "routing"
        else {}
    )
    return {
        "started": agg["startedAt"],
        "claude": agg["claudeVersion"],
        "steer": run["plugins"][0]["version"],
        "executor": run.get("modelOverride"),
        "judge": run.get("judgeModel"),
        "cases": len(cases),
        "runs": len(cases[0]["arms"]["with"]),
        **delta,
        "score": round(agg["aggregates"]["overallScore"], 3),
        "costUsd": round(agg["costUsd"], 2),
        "minutes": round(agg["durationSeconds"] / 60),
        "below": {
            c["name"]: round(c["aggregates"]["score"], 2)
            for c in cases
            if c["aggregates"]["score"] < 1
        },
    }


def load(suite: str = "routing") -> list[dict]:
    path = ledger_path(suite)
    if not path.is_file():
        return []
    return [json.loads(line) for line in path.read_text().splitlines() if line.strip()]


def rejection(agg: dict, recorded: set[str], force: bool, suite: str = "routing") -> str | None:
    if agg.get("partial"):
        return "partial run"
    if any(c.get("dir", "").startswith("evals/e2e/") != (suite == "e2e") for c in agg["cases"]):
        return f"not a sweep of the {suite} suite"
    if suite == "routing" and "meanDelta" not in agg["aggregates"]:
        return "no baseline arm (run without --ablation with-without)"
    if agg["startedAt"] in recorded:
        return "already recorded"
    if not force and len(agg["cases"]) < suite_size(suite):
        return f"{len(agg['cases'])} of {suite_size(suite)} cases - not a full sweep (--force)"
    return None


def add(dirs: list[Path], force: bool, suite: str = "routing") -> int:
    rows = load(suite)
    recorded = {r["started"] for r in rows}
    added = 0
    for d in dirs:
        agg = json.loads((d / "aggregate-result.json").read_text())
        why = rejection(agg, recorded, force, suite)
        if why:
            print(f"skip {d.name}: {why}", file=sys.stderr)
            continue
        rows.append(entry(agg, suite))
        recorded.add(agg["startedAt"])
        added += 1
    rows.sort(key=lambda r: r["started"])
    path = ledger_path(suite)
    path.write_text("".join(json.dumps(r) + "\n" for r in rows))
    print(f"recorded {added} sweep(s) in {path.relative_to(EVALS.parents[2])}")
    return 0


def show(suite: str = "routing") -> int:
    if suite != "routing":
        print(
            f"{'started':16}  {'steer':7} {'cases':>5} {'runs':>4} "
            f"{'score':>5} {'cost':>5} {'min':>4}"
        )
        for r in load(suite):
            low = " ".join(f"{k.removeprefix('e2e-')}:{v}" for k, v in r["below"].items())
            print(
                f"{r['started'][:16]}  {r['steer']:7} {r['cases']:5} {r['runs']:4} "
                f"{r['score']:5.2f} {r['costUsd']:5.0f} {r['minutes']:4}  {low}"
            )
        return 0
    print(
        f"{'started':16}  {'steer':7} {'cases':>5} {'runs':>4} {'delta':>5} {'of max':>6} "
        f"{'score':>5} {'cost':>5} {'min':>4}  below 1.0"
    )
    for r in load():
        print(
            f"{r['started'][:16]}  {r['steer']:7} {r['cases']:5} {r['runs']:4} "
            f"{r['meanDelta']:5.2f} {r['meanDelta'] / r['ceiling']:6.0%} {r['score']:5.2f} "
            f"{r['costUsd']:5.0f} {r['minutes']:4}  "
            + " ".join(f"{k.removeprefix('routes-')}:{v}" for k, v in r["below"].items())
        )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--suite", choices=sorted(SUITES), default="routing")
    sub = parser.add_subparsers(dest="cmd")
    add_p = sub.add_parser("add", help="record finished sweeps")
    add_p.add_argument("dirs", nargs="*", type=Path)
    add_p.add_argument("--latest", action="store_true", help="the newest results/<ts>/")
    add_p.add_argument("--force", action="store_true", help="accept a subset of the suite")
    args = parser.parse_args(argv)
    if args.cmd != "add":
        return show(args.suite)
    dirs = list(args.dirs)
    if args.latest:
        dirs.append(max(p for p in RESULTS.iterdir() if p.is_dir()))
    if not dirs:
        parser.error("add needs a results dir or --latest")
    return add(dirs, args.force, args.suite)


if __name__ == "__main__":
    sys.exit(main())
