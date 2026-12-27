#!/usr/bin/env python3
"""Record once, then reproduce the passive 10/50-year three-campaign baseline.

Run scripts/run-campaign-audits.sh --record for a NEW baseline, or --check to
recompute and compare every gameplay field. Existing Living World before/after
snapshots and their filenames are deliberately untouched.
"""

import argparse
import copy
from datetime import date
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / "docs/campaign-audit/raw"
SCRATCH = ROOT / "build/campaign-audit"
OUTPUT = ROOT / "build/balance"
# Different passive observers change which state is AI. They are NOT
# independent random seeds or seven statistically independent trials.
CASES = (
    ("western_eurasia_1444", "england", "data/scenarios/1444.json"),
    ("western_eurasia_1444", "france", "data/scenarios/1444.json"),
    ("western_eurasia_1444", "ottomans", "data/scenarios/1444.json"),
    ("marmara_source_1444", "byzantium", "data/scenarios/marmara_1444.json"),
    ("marmara_source_1444", "ottomans", "data/scenarios/marmara_1444.json"),
    ("britain_polity_1444", "england", "data/scenarios/britain_1444.json"),
    ("britain_polity_1444", "scotland", "data/scenarios/britain_1444.json"),
)
HORIZONS = (10, 50)
VOLATILE = ("headless_audit_ms", "linux_headless_peak_rss_kb")


def godot_binary() -> str:
    configured = os.environ.get("GODOT_BIN", "")
    path = configured or str(ROOT / ".local/bin/godot")
    if not Path(path).is_file() and not configured:
        path = shutil.which("godot4") or shutil.which("godot") or ""
    if not path:
        raise ValueError("Godot not found; run ./scripts/install-godot.sh or set GODOT_BIN.")
    version = subprocess.check_output([path, "--headless", "--version"], text=True).strip()
    if not version.startswith("4.8."):
        raise ValueError(f"This baseline requires Godot 4.8, found {version}.")
    print(f"Godot: {version}", flush=True)
    return path


def filename(scenario: str, observer: str, years: int) -> str:
    return f"campaign-{scenario}-{observer}-{years}y.json"


def stable(data: dict) -> dict:
    """Only wall time and process RSS depend on the machine, never game data."""
    result = copy.deepcopy(data)
    for key in VOLATILE:
        result.pop(key)
    return result


def stable_hash(data: dict) -> str:
    encoded = json.dumps(stable(data), sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode()
    return hashlib.sha256(encoded).hexdigest()


def first_difference(actual, expected, path="$") -> str:
    if type(actual) is not type(expected):
        return f"{path}: type {type(actual).__name__} != {type(expected).__name__}"
    if isinstance(actual, dict):
        if actual.keys() != expected.keys():
            return f"{path}: keys {sorted(actual.keys() ^ expected.keys())}"
        for key in sorted(actual):
            diff = first_difference(actual[key], expected[key], f"{path}.{key}")
            if diff:
                return diff
    elif isinstance(actual, list):
        if len(actual) != len(expected):
            return f"{path}: length {len(actual)} != {len(expected)}"
        for index, (item, wanted) in enumerate(zip(actual, expected)):
            diff = first_difference(item, wanted, f"{path}[{index}]")
            if diff:
                return diff
    elif actual != expected:
        return f"{path}: {actual!r} != {expected!r}"
    return ""


def check_structure(data: dict, scenario_id: str, observer: str, scenario_file: str, years: int) -> None:
    source = json.loads((ROOT / scenario_file).read_text(encoding="utf-8"))
    start = source["start_date"]
    first = date(start["year"], start["month"], start["day"])
    last = date(first.year + years, first.month, first.day)
    assert data["phase"] == "campaign" and data["audit_version"] == 4
    assert data["save_version"] == 7 and data["scenario_id"] == scenario_id
    assert data["observer"] == observer and observer in {c["id"] for c in source["countries"]}
    assert data["passive_player"] is True and data["fictional_event_choice"] == "decline"
    assert data["years"] == years and data["days"] == (last - first).days
    assert data["start"] == first.isoformat() and data["end"] == last.isoformat()
    assert data["disk_reload_and_60_day_continuation"] is True
    assert data["year_25_disk_reload_and_60_day_continuation"] is (True if years == 50 else None)
    assert set(data["countries"]) == {c["id"] for c in source["countries"]}
    assert len(data["annual"]) == years + 1
    for index, annual in enumerate(data["annual"]):
        assert annual["year"] == index
        assert annual["date"] == date(first.year + index, first.month, first.day).isoformat()
        assert set(annual["countries"]) == set(data["countries"])
    assert data["summary"]["declared"] == data["annual"][-1]["declared_total"]
    assert data["summary"]["resolved"] == data["annual"][-1]["ended_total"]
    assert data["summary"]["declared"] == data["summary"]["resolved"] + data["summary"]["active_at_horizon"]
    assert len(data["wars"]) == data["summary"]["declared"]
    assert data["headless_audit_ms"] >= 0 and data["linux_headless_peak_rss_kb"] > 0


def import_project(binary: str) -> None:
    """Index global GDScript classes in a fresh checkout before running scripts."""
    proc = subprocess.run([binary, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                          timeout=300, check=False)
    (SCRATCH / "godot-import.log").write_text(proc.stdout, encoding="utf-8")
    if proc.returncode != 0 or re.search(r"(?m)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:)", proc.stdout):
        raise RuntimeError(f"Godot project import failed:\n{proc.stdout[-4000:]}")


def run_case(binary: str, scenario: str, observer: str, years: int) -> dict:
    name = filename(scenario, observer, years)
    output = OUTPUT / name
    output.unlink(missing_ok=True)  # Do not accept an earlier, stale successful run.
    command = [binary, "--headless", "--path", str(ROOT), "--script", "res://tools/balance_audit.gd",
               "--", "campaign", scenario, observer, str(years)]
    proc = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, timeout=600, check=False)
    (SCRATCH / name.replace(".json", ".log")).write_text(proc.stdout, encoding="utf-8")
    if proc.returncode != 0 or re.search(r"(?m)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:|FAIL:)", proc.stdout):
        raise RuntimeError(f"Godot audit failed: {name}\n{proc.stdout[-4000:]}")
    if not output.is_file():
        raise RuntimeError(f"Godot did not produce {output}")
    return json.loads(output.read_text(encoding="utf-8"))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--record", action="store_true", help="write a NEW immutable baseline (fails if it exists)")
    mode.add_argument("--check", action="store_true", help="recompute and compare all non-volatile gameplay fields")
    args = parser.parse_args()
    SCRATCH.mkdir(parents=True, exist_ok=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    # Godot also scans ignored scratch directories for global script classes.
    (ROOT / "build/.gdignore").touch()
    targets = [BASELINE / filename(s, o, y) for s, o, _ in CASES for y in HORIZONS]
    if args.record and any(target.exists() for target in targets):
        raise ValueError("Baseline already exists; use --check. Never overwrite archived evidence.")
    if args.check and any(not target.is_file() for target in targets):
        raise ValueError("Baseline is incomplete; record all cases once with --record.")
    binary = godot_binary()
    import_project(binary)
    results = {}
    for scenario, observer, source in CASES:
        for years in HORIZONS:
            name = filename(scenario, observer, years)
            data = run_case(binary, scenario, observer, years)
            check_structure(data, scenario, observer, source, years)
            results[scenario, observer, years] = data
            if args.check:
                expected = json.loads((BASELINE / name).read_text(encoding="utf-8"))
                check_structure(expected, scenario, observer, source, years)
                difference = first_difference(stable(data), stable(expected))
                if difference:
                    raise ValueError(f"{name} does not reproduce: {difference}")
            summary = data["summary"]
            print(f"{scenario} / {observer} / {years}y: wars {summary['declared']}/{summary['resolved']}, "
                  f"treaties {sum(summary['treaty_signed'].values())}, "
                  f"end median {data['annual'][-1]['median_treasury']}, "
                  f"save PASS, stable SHA256 {stable_hash(data)[:12]}", flush=True)
        short = results[scenario, observer, 10]["annual"]
        long = results[scenario, observer, 50]["annual"]
        difference = first_difference(short, long[:11])
        if difference:
            raise ValueError(f"10y/50y prefixes differ for {scenario}/{observer}: {difference}")
    if args.record:
        BASELINE.mkdir(parents=True, exist_ok=True)
        for scenario, observer, _ in CASES:
            for years in HORIZONS:
                name = filename(scenario, observer, years)
                shutil.copyfile(OUTPUT / name, BASELINE / name)
        print(f"Recorded {len(targets)} new snapshots in {BASELINE}")
    else:
        print(f"CAMPAIGN AUDIT: PASS ({len(targets)} archived snapshots, all deterministic gameplay fields)")


if __name__ == "__main__":
    try:
        main()
    except (AssertionError, OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"CAMPAIGN AUDIT: FAIL: {error}", file=sys.stderr)
        raise SystemExit(1) from error
