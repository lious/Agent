"""Official V-013 acceptance adapter. Delegates to tools/spikes/realesrgan/run_probe.py."""
from __future__ import annotations

import runpy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PROBE = ROOT / "tools/spikes/realesrgan/run_probe.py"


def main() -> int:
    sys.argv[0] = str(PROBE)
    runpy.run_path(str(PROBE), run_name="__main__")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
