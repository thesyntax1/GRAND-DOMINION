#!/usr/bin/env bash
# Only after the immutable baseline: paired 3.4 -> 1.5 *audit* threshold.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec python3 "$root/tools/diagnostic_experiment.py" "$@"
