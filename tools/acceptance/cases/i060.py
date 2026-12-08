"""I-060 acceptance adapter. Reuses the V-024 / I-060 limiter probe.

Does not claim the official V-024=advanced-dsp gate. The probe report
keeps advancedDspQualified=false and defaultExportUsesLimiter=false.
"""
from __future__ import annotations

import runpy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PROBE = ROOT / "tools/spikes/limiter/run_probe.py"


def main() -> int:
    sys.argv[0] = str(PROBE)
    runpy.run_path(str(PROBE), run_name="__main__")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
