#!/usr/bin/env bash
# Opt-in diagnostic archive; never replaces existing campaign/balance evidence.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec python3 "$root/tools/simulation_diagnostics.py" "$@"
