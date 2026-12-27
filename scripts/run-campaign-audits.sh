#!/usr/bin/env bash
# Three-scenario passive 10/50-year baseline. --record only once; --check in CI.
# Never changes the archived Living World before/after fixtures.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec python3 "$root/tools/campaign_audit.py" "$@"
