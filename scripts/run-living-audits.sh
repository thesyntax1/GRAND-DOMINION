#!/usr/bin/env bash
# Reproduce the ten *after* Living World audits; never overwrite the pre-change baseline.
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT_BIN:-$root/.local/bin/godot}"
if [[ ! -x "$godot" ]]; then
  if [[ -z "${GODOT_BIN:-}" ]] && command -v godot4 >/dev/null; then
    godot="$(command -v godot4)"
  elif [[ -z "${GODOT_BIN:-}" ]] && command -v godot >/dev/null; then
    godot="$(command -v godot)"
  else
    echo "Godot bulunamadı. Önce ./scripts/install-godot.sh çalıştırın." >&2
    exit 1
  fi
fi
if [[ ! "$("$godot" --headless --version)" == 4.8.* ]]; then
  echo "Yalnız Godot 4.8 ile karşılaştırılabilir audit üretilebilir." >&2
  exit 1
fi

mkdir -p -- "$root/build/living-world" "$root/docs/living-world/raw"
for scenario_observer in \
  western_eurasia_1444:england western_eurasia_1444:france western_eurasia_1444:ottomans \
  marmara_source_1444:byzantium marmara_source_1444:ottomans; do
  scenario="${scenario_observer%%:*}"
  observer="${scenario_observer#*:}"
  for years in 20 50; do
    source="$root/build/balance/after-$scenario-$observer.json"
    target="$root/docs/living-world/raw/after$years-$scenario-$observer.json"
    log="$root/build/living-world/after$years-$scenario-$observer.log"
    rm -f -- "$source"  # A previous shorter run is never mistaken for this one.
    if ! "$godot" --headless --path "$root" --script res://tools/balance_audit.gd -- \
      after "$scenario" "$observer" "$years" > "$log" 2>&1; then
      cat "$log" >&2
      exit 1
    fi
    if grep -Eq 'ERROR:|SCRIPT ERROR:|Parse Error:' "$log"; then
      cat "$log" >&2
      exit 1
    fi
    python3 - "$source" "$scenario" "$observer" "$years" <<'PY'
import json
import sys

source, scenario, observer, years = sys.argv[1:]
with open(source, encoding="utf-8") as stream:
    data = json.load(stream)
assert data["phase"] == "after" and data["audit_version"] == 3
assert data["scenario_id"] == scenario and data["observer"] == observer
assert data["years"] == int(years) and len(data["annual"]) == int(years) + 1
assert data["passive_player"] and data["fictional_event_choice"] == "decline"
assert data["disk_reload_and_60_day_continuation"] is True
assert data["year_25_disk_reload_and_60_day_continuation"] is (True if int(years) == 50 else None)
PY
    cp -- "$source" "$target"
    printf '%s / %s / %s yıl: %s\n' "$scenario" "$observer" "$years" "${target#"$root"/}"
  done
done
printf '10 Living World audit dosyası tamamlandı; before* bazına dokunulmadı.\n'
