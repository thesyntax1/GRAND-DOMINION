#!/usr/bin/env python3
"""Record/check opt-in, source-itemized monthly and war-decision evidence.

The archived campaign audit is never overwritten. The seven observer assignments
are deterministic counterfactuals, not seven random seeds or independent trials.
"""

import argparse
from collections import Counter
from datetime import date
import json
from pathlib import Path
import re
import subprocess
import sys

from campaign_audit import CASES, HORIZONS, ROOT, SCRATCH, first_difference, godot_binary, import_project

BASELINE = ROOT / "docs/simulation-diagnostics/raw"
OUTPUT = ROOT / "build/diagnostics"


def filename(scenario: str, observer: str, years: int, parameter: str = "baseline", mode: str = "measured") -> str:
    label = parameter.replace(".", "p").replace("-", "m")
    return f"diagnostics-{scenario}-{observer}-{years}y-{label}-{mode}.json"


def run_case(binary: str, scenario: str, observer: str, years: int,
             parameter: str = "baseline", mode: str = "measured") -> dict:
    name = filename(scenario, observer, years, parameter, mode)
    output = OUTPUT / name
    output.unlink(missing_ok=True)
    command = [binary, "--headless", "--path", str(ROOT), "--script",
               "res://tools/simulation_diagnostics.gd", "--", scenario, observer, str(years), parameter, mode]
    proc = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, timeout=900, check=False)
    (SCRATCH / name.replace(".json", ".log")).write_text(proc.stdout, encoding="utf-8")
    if proc.returncode != 0 or re.search(r"(?m)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:|FAIL:)", proc.stdout):
        raise RuntimeError(f"{name} failed:\n{proc.stdout[-4000:]}")
    if not output.is_file():
        raise RuntimeError(f"Godot did not write {name}: {proc.stdout[-2000:]}")
    return json.loads(output.read_text(encoding="utf-8"))


def validate(data: dict, source: str, scenario: str, observer: str, years: int,
             parameter: str = "baseline", mode: str = "measured") -> None:
    fixture = json.loads((ROOT / source).read_text(encoding="utf-8"))
    start = date(**fixture["start_date"])
    end = date(start.year + years, start.month, start.day)
    assert data["schema_version"] == 1 and data["scenario_id"] == scenario
    assert data["observer"] == observer and observer in {c["id"] for c in fixture["countries"]}
    assert data["years"] == years and data["days"] == (end - start).days
    assert data["start"] == start.isoformat() and data["end"] == end.isoformat()
    assert data["passive_player"] is True and data["fictional_event_choice"] == "decline"
    assert data["random_seed"] is None and data["baseline_threshold"] == 3.4
    assert data["single_variable"] == "LivingAIDirector.war_threshold"
    assert data["threshold"] == (3.4 if parameter == "baseline" else float(parameter))
    assert data["instrumented"] is (mode == "measured")
    assert set(data["final_countries"]) == {c["id"] for c in fixture["countries"]}
    if mode == "unmeasured":
        assert data["diagnostics"] == {}
        return
    diagnostic = data["diagnostics"]
    assert not diagnostic["errors"], diagnostic["errors"][:5]
    months = diagnostic["months"]
    # Calendar months: opening month is partial if the scenario begins on the
    # 11th; the horizon month is partial but includes its actual first-day tick.
    assert len(months) == years * 12 + 1
    assert months[0]["from"] == data["start"] and months[-1]["through"] == data["end"]
    assert sum(row["budget_ticks"] for m in months for row in m["countries"].values()) == years * 12 * len(fixture["countries"])
    for month in months:
        assert set(month["countries"]) == set(data["final_countries"])
        for row in month["countries"].values():
            assert row["reconciliation_error"] == 0
            total_in = sum(row["income"].values())
            total_out = sum(row["outgo"].values())
            assert abs(row["opening"] + total_in - total_out - row["closing"]) < 0.00011
            assert "unitemized_expense" not in row["outgo"]  # fail on an unclassified real budget charge
    assert len(diagnostic["planner_passes"]) == (data["days"] // 91) * len(fixture["countries"])
    assert all(e["actor"] != observer and e["target"] != e["actor"]
               and e["gate"] != "unmeasured" for e in diagnostic["war_evaluations"])
    assert sum(e["allowed"] for e in diagnostic["declaration_attempts"]) == len(diagnostic["declarations"])
    assert months[-1]["countries"][observer]["closing"] == data["final_countries"][observer]["treasury"]
    if parameter == "baseline":
        old = ROOT / "docs/campaign-audit/raw" / f"campaign-{scenario}-{observer}-{years}y.json"
        archived = json.loads(old.read_text(encoding="utf-8"))
        assert len(diagnostic["declarations"]) == archived["summary"]["declared"]
        for id, current in data["final_countries"].items():
            old_final = archived["annual"][-1]["countries"][id]
            assert current["treasury"] == old_final["treasury"] and current["land"] == old_final["land"]


def check_prefix(short: dict, long: dict, scenario: str, observer: str) -> None:
    assert short["starting_save_sha256"] == long["starting_save_sha256"]
    a, b = short["diagnostics"], long["diagnostics"]
    # Compare only completed calendar months. The last bucket is partial for
    # every case (and Marmara's initial 11th-of-month bucket is partial too).
    for index, month in enumerate(a["months"]):
        if month["complete"]:
            difference = first_difference(month, b["months"][index])
            if difference:
                raise ValueError(f"{scenario}/{observer}: monthly 10/50 prefix: {difference}")
    for field in ("war_evaluations", "planner_passes", "declaration_attempts", "declarations"):
        before = a[field]
        matching = [row for row in b[field] if row["day"] <= short["days"]]
        difference = first_difference(before, matching)
        if difference:
            raise ValueError(f"{scenario}/{observer}: {field} 10/50 prefix: {difference}")


def summarize(data: dict) -> str:
    d = data["diagnostics"]
    gates = Counter(e["gate"] + (":" + e["rule"] if e["gate"] == "declaration_rule" else "")
                    for e in d["war_evaluations"])
    preferred = sum(p.get("preferred_action") == "war" for p in d["planner_passes"])
    return (f"evaluations {len(d['war_evaluations'])} gates {dict(sorted(gates.items()))} "
            f"preferred {preferred} attempted {len(d['declaration_attempts'])} "
            f"declared {len(d['declarations'])} reconciled-months {len(d['months'])}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group(required=True)
    modes.add_argument("--record", action="store_true", help="archive new diagnostic baseline only; never overwrite")
    modes.add_argument("--check", action="store_true", help="recompute and compare archived diagnostic baseline")
    args = parser.parse_args()
    targets = [BASELINE / filename(s, o, years) for s, o, _ in CASES for years in HORIZONS]
    if args.record and any(p.exists() for p in targets):
        raise ValueError("Diagnostic archive exists; never overwrite it. Use --check.")
    if args.check and any(not p.is_file() for p in targets):
        raise ValueError("The diagnostic baseline is incomplete; first run --record.")
    SCRATCH.mkdir(parents=True, exist_ok=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    binary = godot_binary()
    import_project(binary)
    for scenario, observer, source in CASES:
        results = {}
        for years in HORIZONS:
            data = run_case(binary, scenario, observer, years)
            validate(data, source, scenario, observer, years)
            if args.check:
                archived = json.loads((BASELINE / filename(scenario, observer, years)).read_text(encoding="utf-8"))
                validate(archived, source, scenario, observer, years)
                difference = first_difference(data, archived)
                if difference:
                    raise ValueError(f"{scenario}/{observer}/{years} differs from archive: {difference}")
            results[years] = data
            print(f"{scenario} / {observer} / {years}y: {summarize(data)}", flush=True)
        check_prefix(results[10], results[50], scenario, observer)
    if args.record:
        BASELINE.mkdir(parents=True, exist_ok=True)
        for scenario, observer, _ in CASES:
            for years in HORIZONS:
                source = OUTPUT / filename(scenario, observer, years)
                (BASELINE / source.name).write_bytes(source.read_bytes())
    print(f"SIMULATION DIAGNOSTICS: PASS ({len(targets)} {'new' if args.record else 'archived'} paired baseline runs)")


if __name__ == "__main__":
    try:
        main()
    except (AssertionError, OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"SIMULATION DIAGNOSTICS: FAIL: {error}", file=sys.stderr)
        raise SystemExit(1) from error
