"""The routing-eval ledger: entries distilled right, and only full sweeps recorded."""

from __future__ import annotations

import importlib.util
import json

import pytest
from conftest import REPO_ROOT

EVALS = REPO_ROOT / "plugins/steer/evals"
_spec = importlib.util.spec_from_file_location("ledger", EVALS / "ledger.py")
assert _spec and _spec.loader
ledger = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ledger)


def _case(name: str, score: float, negative: bool = False) -> dict:
    routed = {"name": "routed", "config": {"tool": "Skill"}}
    if negative:
        routed["config"] |= {"min": 0, "max": 0}
    return {
        "name": name,
        "graders": [{"name": "answer", "config": {}}, routed],
        "arms": {"with": [{}, {}, {}], "without": [{}, {}, {}]},
        "aggregates": {"score": score},
    }


def _agg(cases: list[dict], **extra) -> dict:
    return {
        "startedAt": "2026-10-15T12:10:18.401Z",
        "claudeVersion": "2.1.300",
        "costUsd": 22.9122,
        "durationSeconds": 3676,
        "partial": False,
        "suite": {
            "plugins": [{"version": "7.9.0"}],
            "modelOverride": "claude-sonnet-5-5",
            "judgeModel": "claude-opus-5-5",
        },
        "cases": cases,
        "aggregates": {"meanDelta": 0.75, "overallScore": 0.9},
    } | extra


def test_ceiling_excludes_negative_cases():
    e = ledger.entry(_agg([_case("a", 1), _case("b", 0.73), _case("c", 1), _case("n", 1, True)]))
    assert e["ceiling"] == 0.75
    assert e["runs"] == 3
    assert e["below"] == {"b": 0.73}
    assert (e["costUsd"], e["minutes"]) == (22.91, 61)


@pytest.mark.parametrize(
    ("extra", "force", "reason"),
    [
        ({"partial": True}, True, "partial"),
        ({}, False, "not a full sweep"),
    ],
)
def test_rejects_what_is_not_a_comparable_sweep(extra, force, reason):
    agg = _agg([_case("a", 1)], **extra)
    assert reason in ledger.rejection(agg, set(), force)


def test_rejects_a_sweep_already_recorded():
    agg = _agg([_case("a", 1)])
    assert ledger.rejection(agg, {agg["startedAt"]}, True) == "already recorded"


def test_committed_ledger_is_well_formed():
    keys = set(ledger.entry(_agg([_case("a", 1)])))
    delta = {"ceiling", "meanDelta"}
    rows = [json.loads(line) for line in (EVALS / "ledger.jsonl").read_text().splitlines()]
    assert rows
    assert [r["started"] for r in rows] == sorted(r["started"] for r in rows)
    for r in rows:
        assert set(r) in (keys, keys - delta)
        if "meanDelta" in r:
            assert 0 <= r["meanDelta"] <= r["ceiling"] <= 1


def test_a_routing_sweep_without_a_baseline_is_recorded_and_shown(tmp_path, monkeypatch, capsys):
    agg = _agg([_case("a", 1), _case("b", 0.6)], aggregates={"overallScore": 0.8})
    for case in agg["cases"]:
        del case["arms"]["without"]
    assert ledger.rejection(agg, set(), True) is None
    row = ledger.entry(agg)
    assert not {"ceiling", "meanDelta"} & set(row)
    assert (row["runs"], row["score"]) == (3, 0.8)

    paired = ledger.entry(_agg([_case("a", 1)]))
    path = tmp_path / "ledger.jsonl"
    path.write_text("".join(json.dumps(r) + "\n" for r in (paired, row)), encoding="utf-8")
    monkeypatch.setattr(ledger, "LEDGER", path)
    assert ledger.show() == 0
    _, with_baseline, without = capsys.readouterr().out.splitlines()
    assert "75%" in with_baseline
    assert "%" not in without


def _e2e_agg(names: list[str], **extra) -> dict:
    cases = [_case(n, 1) | {"dir": f"evals/e2e/{n}"} for n in names]
    agg = _agg(cases, **extra)
    del agg["aggregates"]["meanDelta"]
    return agg


def test_an_e2e_entry_has_no_baseline_columns():
    e = ledger.entry(_e2e_agg(["e2e-a", "e2e-b"]))
    assert "meanDelta" not in e
    assert "ceiling" not in e
    assert (e["cases"], e["runs"], e["score"]) == (2, 3, 0.9)


def test_a_sweep_is_recorded_only_in_its_own_suite():
    e2e = _e2e_agg(["e2e-a"])
    assert ledger.rejection(e2e, set(), True, "e2e") is None
    assert "not a sweep of the routing suite" in ledger.rejection(e2e, set(), True)
    assert "not a sweep of the e2e suite" in ledger.rejection(
        _agg([_case("a", 1)]), set(), True, "e2e"
    )
    assert "not a full sweep" in ledger.rejection(e2e, set(), False, "e2e")
    assert ledger.suite_size("e2e") == sum(
        1 for p in (EVALS / "e2e").iterdir() if (p / "case.yaml").is_file()
    )
