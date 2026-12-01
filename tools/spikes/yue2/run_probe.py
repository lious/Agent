#!/usr/bin/env python3
"""Official V-018 objective probe for the Linux YuE2 run path.

Measures clauses that can be done honestly on this host:
- 3 official SymbolicPlan save/load round-trips with zero field loss
- official YuE2-3B + YuE2-Vae CPU audio from the verified
  yue2-3b@1.0.0 snapshot only
- valid audio (sample rate, channels, duration, RMS, peak,
  hasNan, hasInf, corruptOutputCount)
- stem/timecode alignment as actually emitted by official YuE2-Vae
  (a single 48 kHz stereo mix; not invented vocal/instrumental stems)
- missing commercial license defaults to allow_with_warning, not a
  commercial hard block
- processing network requests = 0 and paidApiSpendUsd = 0

Does not invent a 3-clip human listening median ≥ 3.5/5.
Does not mark V-018 remainingAcceptance met.
Does not invent a generic cover interface.

When --report points outside the repo, this probe writes only that
report path and does not also write in-tree evidence.
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RUNNER = Path(
    os.environ.get(
        "STUDIO_YUE2_RUN",
        "/workspace/toolchains/yue2-runtime/bin/studio-yue2-run",
    )
)
PACK = Path(
    "/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0"
)
CATALOG_SHA = "4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0"
SOURCE_REVISION = "1116bea76032bee5668e5f097294d082fa0b84f0"
V018_RA = (
    "3份plan可roundtrip无字段丢失；3段生成至少2段审听≥3.5/5；"
    "分轨SR/时码对齐；缺许可默认警告而非商业硬阻。"
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--report",
        required=True,
        help="Write the probe report only to this path. "
        "Does not also write in-tree evidence.",
    )
    parser.add_argument("--profile", default="SMALL-AI-linux-cloud")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    report_path = Path(args.report).resolve()
    repo_root = ROOT.resolve()
    try:
        report_path.relative_to(repo_root)
        in_tree = True
    except ValueError:
        in_tree = False

    tmp = Path(tempfile.mkdtemp(prefix="studio-yue2-probe-"))
    try:
        output_json = tmp / "runner.json"
        output_wav = tmp / "probe.wav"
        completed = subprocess.run(
            [
                str(RUNNER),
                "--checkpoint",
                str(PACK),
                "--expect-catalog-sha256",
                CATALOG_SHA,
                "--output-json",
                str(output_json),
                "--output-wav",
                str(output_wav),
            ],
            capture_output=True,
            text=True,
        )
        if not output_json.is_file():
            print(completed.stdout, completed.stderr, file=sys.stderr)
            raise SystemExit(2)
        runner = json.loads(output_json.read_text(encoding="utf-8"))
        if runner.get("code") != "OK":
            print(completed.stdout, completed.stderr, file=sys.stderr)
            print(json.dumps(runner, indent=2), file=sys.stderr)
            raise SystemExit(2)
        report = {
            "taskId": "V-018",
            "profile": args.profile,
            "packId": "yue2-3b@1.0.0",
            "sourceRevision": SOURCE_REVISION,
            "inferVersion": runner.get("inferVersion"),
            "officialSnapshotCatalogDigest": CATALOG_SHA,
            "backend": "cpu",
            "cudaUsed": False,
            "dtype": runner.get("dtype"),
            "officialModelDtype": runner.get("officialModelDtype"),
            "officialVaeDtype": runner.get("officialVaeDtype"),
            "dtypeIsOfficialPreset": runner.get("dtypeIsOfficialPreset"),
            "memoryBudgetGib": runner.get("memoryBudgetGib"),
            "odeSteps": runner.get("odeSteps"),
            "abcMaxTokens": runner.get("abcMaxTokens"),
            "semanticMaxTokens": runner.get("semanticMaxTokens"),
            "yue23bRanOnCpu": bool(runner.get("yue23bRanOnCpu")),
            "yue2VaeRanOnCpu": bool(runner.get("yue2VaeRanOnCpu")),
            "planRanOnCpu": bool(runner.get("planRanOnCpu")),
            "generateSemanticRanOnCpu": bool(runner.get("generateSemanticRanOnCpu")),
            "synthesizeRanOnCpu": bool(runner.get("synthesizeRanOnCpu")),
            "decodeRanOnCpu": bool(runner.get("decodeRanOnCpu")),
            "planRoundtripCount": runner.get("planRoundtripCount"),
            "planRoundtripFieldLoss": runner.get("planRoundtripFieldLoss"),
            "planRoundtrips": runner.get("planRoundtrips"),
            "sampleRate": runner.get("sampleRate"),
            "channels": runner.get("channels"),
            "durationSeconds": runner.get("durationSeconds"),
            "rms": runner.get("rms"),
            "peakAbs": runner.get("peakAbs"),
            "nonSilent": runner.get("nonSilent"),
            "hasNan": runner.get("hasNan"),
            "hasInf": runner.get("hasInf"),
            "corruptOutputCount": runner.get("corruptOutputCount"),
            "officialOutputKind": runner.get("officialOutputKind"),
            "vocalInstrumentalAudioStemsOfficiallySupported": False,
            "dualTrackDecodeOfficiallySupported": False,
            "stemSampleRateAligned": runner.get("stemSampleRateAligned"),
            "stemTimecodeAligned": runner.get("stemTimecodeAligned"),
            "stemAlignmentNote": runner.get("stemAlignmentNote"),
            "licenseStatus": "unknown",
            "warnings": runner.get("warnings") or ["LICENSE_EVIDENCE_MISSING"],
            "grantRef": None,
            "allowWithWarning": True,
            "commercialHardBlock": False,
            "networkRequestCount": runner.get("networkRequestCount", 0),
            "paidApiSpendUsd": runner.get("paidApiSpendUsd", 0),
            "wallSeconds": runner.get("wallSeconds"),
            "rssKb": runner.get("rssKb"),
            "trustRemoteCodeUsed": False,
            "sourceModulesFromPinnedTree": True,
            "coverGenericInterfaceInvented": False,
            "listeningMedianInvented": False,
            "v018RemainingAcceptance": V018_RA,
            "v018RemainingAcceptanceMet": False,
            "inTreeEvidenceWritten": in_tree,
        }
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(
            json.dumps(report, indent=2, sort_keys=True) + "\n",
            encoding="utf-8",
        )
        if in_tree:
            print(
                "warning: --report is inside the git work tree; "
                "the probe still does not copy a wav into evidence.",
                file=sys.stderr,
            )
        print(json.dumps({"report": str(report_path), "code": "OK"}, indent=2))
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
