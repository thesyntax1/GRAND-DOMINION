#!/usr/bin/env python3
"""Paired, audit-only one-variable A/B: war threshold 3.4 -> 1.5.

Chosen AFTER archived Britain baseline: England scored 1.576798 (181/200
quarters when Scotland is passive), below 3.4; Scotland was blocked upstream
by its 0.882 strategic ratio and should not be 'fixed' by a threshold tweak.
The override is diagnostic-only; this script does not change shipped balance.
"""

import argparse
import json
import sys
from pathlib import Path
import subprocess

from campaign_audit import CASES, HORIZONS, ROOT, SCRATCH, first_difference, godot_binary, import_project
from simulation_diagnostics import BASELINE, OUTPUT, check_prefix, filename, run_case, summarize, validate

THRESHOLD = "1.5"


def paired(baseline: dict, variant: dict, scenario: str, observer: str, years: int) -> None:
    for field in ("scenario_id", "observer", "years", "days", "start", "end", "passive_player",
                  "fictional_event_choice", "random_seed", "starting_save_sha256", "rng_note", "single_variable"):
        assert baseline[field] == variant[field], f"{scenario}/{observer}/{years}: changed {field}"
    assert baseline["threshold"] == 3.4 and variant["threshold"] == float(THRESHOLD)
    assert baseline["instrumented"] is True and variant["instrumented"] is True
    # A/B may change later world state; initial serialized game state must be identical.
    assert set(baseline["final_countries"]) == set(variant["final_countries"])


def control(binary: str, data: dict, scenario: str, observer: str, years: int, parameter: str) -> None:
    other = run_case(binary, scenario, observer, years, parameter, "unmeasured")
    source = next(src for sc, ob, src in CASES if (sc, ob) == (scenario, observer))
    validate(other, source, scenario, observer, years, parameter, "unmeasured")
    assert other["starting_save_sha256"] == data["starting_save_sha256"]
    assert other["final_save_sha256"] == data["final_save_sha256"], (
        f"Instrumentation changed simulation {scenario}/{observer}/{years}/{parameter}"
    )
    print(f"  shadow unmeasured final-state SHA256 matches {parameter}/{observer}/{years}y", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--record", action="store_true", help="archive new 1.5 evidence once, never overwrite")
    mode.add_argument("--check", action="store_true", help="recompute and compare archived 1.5 evidence")
    args = parser.parse_args()
    targets = [BASELINE / filename(s, o, years, THRESHOLD) for s, o, _ in CASES for years in HORIZONS]
    baselines = [BASELINE / filename(s, o, years) for s, o, _ in CASES for years in HORIZONS]
    if any(not p.is_file() for p in baselines):
        raise ValueError("First measure and archive all fourteen unchanged baselines.")
    if args.record and any(p.exists() for p in targets):
        raise ValueError("The one-variable experiment is already archived; never overwrite it.")
    if args.check and any(not p.is_file() for p in targets):
        raise ValueError("The experiment archive is incomplete; record it once before checking.")
    SCRATCH.mkdir(parents=True, exist_ok=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    binary = godot_binary()
    import_project(binary)
    for scenario, observer, source in CASES:
        results = {}
        for years in HORIZONS:
            base = json.loads((BASELINE / filename(scenario, observer, years)).read_text(encoding="utf-8"))
            validate(base, source, scenario, observer, years)
            experiment = run_case(binary, scenario, observer, years, THRESHOLD)
            validate(experiment, source, scenario, observer, years, THRESHOLD)
            paired(base, experiment, scenario, observer, years)
            if args.check:
                archived = json.loads((BASELINE / filename(scenario, observer, years, THRESHOLD)).read_text(encoding="utf-8"))
                validate(archived, source, scenario, observer, years, THRESHOLD)
                difference = first_difference(experiment, archived)
                if difference:
                    raise ValueError(f"{scenario}/{observer}/{years} A/B does not reproduce: {difference}")
            results[years] = experiment
            declarations = len(experiment["diagnostics"]["declarations"])
            old = len(base["diagnostics"]["declarations"])
            print(f"{scenario} / {observer} / {years}y: actual wars {old} -> {declarations}; {summarize(experiment)}", flush=True)
            # The Britain observer-role comparison is central. Verify that
            # logging does not change either arm's full serialized game state.
            if scenario == "britain_polity_1444":
                control(binary, base, scenario, observer, years, "baseline")
                control(binary, experiment, scenario, observer, years, THRESHOLD)
        check_prefix(results[10], results[50], scenario, observer)
    if args.record:
        for scenario, observer, _ in CASES:
            for years in HORIZONS:
                name = filename(scenario, observer, years, THRESHOLD)
                (BASELINE / name).write_bytes((OUTPUT / name).read_bytes())
    print(f"CONTROLLED A/B: PASS ({len(targets)} {'new' if args.record else 'archived'} pairs, "
          "British logged/unlogged state digests equal)", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (AssertionError, OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"CONTROLLED A/B: FAIL: {error}", file=sys.stderr)
        raise SystemExit(1) from error
