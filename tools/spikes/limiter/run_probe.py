#!/usr/bin/env python3
"""V-024 / I-060 local CPU limiter probe.

Runs Dart package tests for the ADR 0366 candidate and writes an honest
coverage report. Does not claim official advanced-dsp qualification,
does not push, and does not flip task-status.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DART = Path("/workspace/toolchains/flutter/bin/dart")
FLUTTER_BIN = Path("/workspace/toolchains/flutter/bin")

V024_RA = (
    "目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；"
    "无NaN；同fixture输出误差在冻结容差内。"
)
I060_RA = (
    "truepeak/长度达到V-024；同图预览/导出算法一致；"
    "preset改变可undo；手调音量不被分析改写。"
)


def run(cmd: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env["PATH"] = f"{FLUTTER_BIN}:{FLUTTER_BIN / 'cache' / 'dart-sdk' / 'bin'}:" + env.get(
        "PATH", ""
    )
    return subprocess.run(
        cmd,
        cwd=cwd,
        env=env,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()

    tests = [
        ROOT / "packages/studio_audio_dsp/test/limiter_normalizer_test.dart",
        ROOT / "packages/studio_audio_dsp/test/limiter_export_qualification_test.dart",
    ]
    results = []
    all_ok = True
    for test in tests:
        proc = run([str(DART), "test", str(test), "--reporter", "expanded"], ROOT)
        results.append(
            {
                "test": str(test.relative_to(ROOT)),
                "exitCode": proc.returncode,
                "outputTail": "\n".join(proc.stdout.splitlines()[-40:]),
            }
        )
        if proc.returncode != 0:
            all_ok = False

    # Also emit the in-process qualification JSON via a tiny dart snippet
    # by reusing the unit test assertions; fingerprint is recorded there.
    report = {
        "taskIds": ["V-024", "I-060"],
        "profile": args.profile,
        "candidate": "dart-TruePeakLimiterNode@studio_audio_dsp/ADR-0366",
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "officialGatePassed": False,
        "advancedDspQualified": False,
        "v024Claimed": False,
        "i060Claimed": False,
        "defaultExportUsesLimiter": False,
        "remainingAcceptanceUnchanged": {
            "V-024": V024_RA,
            "I-060": I060_RA,
        },
        "localTestsAllPassed": all_ok,
        "coveredLocally": {
            "V-024": [
                "true-peak ≤ ceiling+0.1dB on pulse/sine/overload/inter-sample (CPU fixtures)",
                "delay-compensated length error ≤ 1 sample",
                "lookahead/flush length+phase on under-ceiling sine / pulse",
                "no NaN on synthesised fixtures",
                "bit-identical repeated runs (fixture fingerprint)",
                "failure path keeps basic gain + clip warning; advanced off",
            ],
            "I-060": [
                "truepeak/length inherit local V-024 checks",
                "same preview/export node via AudioDspRegistry",
                "preset undo/redo",
                "manual gain not rewritten by analysis",
                "export option unavailable until gate; opt-in refused; default off",
            ],
        },
        "notCovered": {
            "V-024": [
                "Official frozen AppProfileVersion / DeviceRuntimeModelFingerprint",
                "Device-signed acceptance adapter against production profile",
            ],
            "I-060": [
                "Official gate V-024=advanced-dsp",
                "native/studio_media/audio_dsp/ (Dart candidate selected instead)",
                "Product UI entry (owned by design; not this spike)",
            ],
        },
        "gaps": [
            "Local CPU green does not authorize export opt-in",
            "task-status V-024 / I-060 stay planned",
            "remainingAcceptance must stay verbatim",
        ],
        "testResults": results,
    }

    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"report": str(args.report), "localTestsAllPassed": all_ok}))
    return 0 if all_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
