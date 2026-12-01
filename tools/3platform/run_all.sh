#!/usr/bin/env bash
# One-shot Linux + Web + Android 3-platform harness.
# Does not push, does not claim physical E2E / XD-010, and does not retry direct RTC.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
# shellcheck source=env.sh
source "$SCRIPT_DIR/env.sh"
REPORT="${1:-$ROOT/tools/3platform/last-report.json}"
exec python3 "$ROOT/tools/acceptance/run_3platform_harness.py" --report "$REPORT"
