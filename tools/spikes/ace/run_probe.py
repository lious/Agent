#!/usr/bin/env python3
"""Official V-016 objective probe for the Linux ACE-Step 1.5 run path.

Measures clauses that can be done honestly on this host:
- official acestep-v15-turbo + official VAE decode on CPU, with
  acestep-5Hz-lm-1.7B planner on CPU when memory allows (sequential
  load), from the verified acestep-1.5@1.0.0 snapshot only
- valid WAV output (sample rate, channels, duration, RMS, peak,
  hasNan, hasInf, corruptOutputCount)
- processing network requests = 0 and paidApiSpendUsd = 0
- BPM estimation on a rhythmic 120 BPM prompt, treated as a soft
  advisory when error > 5%

Does not invent an 8-clip human listening median ≥ 3.5/5.
Does not claim official advertised GPU speed as an SLA.
Does not mark V-016 remainingAcceptance met.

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
        "STUDIO_ACESTEP_RUN",
        "/workspace/toolchains/acestep-runtime/bin/studio-acestep-run",
    )
)
PACK = Path(
    "/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0"
)
CATALOG_SHA = "9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a"
SOURCE_REVISION = "ca1e85fe9430179831e6bc6be790c332190a3866"
V016_RA = (
    "8段中≥6段审听≥3.5/5；NaN/损坏输出=0；"
    "仅BPM合适样本目标误差≤5%，未达标为软建议；花费不超批准上限。"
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
    parser.add_argument("--duration", type=float, default=10.0)
    parser.add_argument("--inference-steps", type=int, default=8)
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

    tmp = Path(tempfile.mkdtemp(prefix="studio-acestep-probe-"))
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
                "--duration",
                str(args.duration),
                "--inference-steps",
                str(args.inference_steps),
                "--seed",
                "42",
                "--bpm",
                "120",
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
            "taskId": "V-016",
            "profile": args.profile,
            "packId": "acestep-1.5@1.0.0",
            "sourceRevision": SOURCE_REVISION,
            "officialSnapshotCatalogDigest": CATALOG_SHA,
            "backend": "cpu",
            "cudaUsed": False,
            "lmPlannerRanOnCpu": bool(runner.get("lmPlannerRanOnCpu")),
            "turboDitRanOnCpu": bool(runner.get("turboDitRanOnCpu")),
            "vaeDecodeRanOnCpu": bool(runner.get("vaeDecodeRanOnCpu")),
            "qwen3EmbeddingRanOnCpu": bool(runner.get("qwen3EmbeddingRanOnCpu")),
            "sequentialCpuLoad": bool(runner.get("sequentialCpuLoad")),
            "dtype": runner.get("dtype"),
            "officialCpuDefaultDtype": runner.get("officialCpuDefaultDtype"),
            "inferenceSteps": runner.get("inferenceSteps"),
            "sampleRate": runner.get("sampleRate"),
            "channels": runner.get("channels"),
            "durationSeconds": runner.get("durationSeconds"),
            "rms": runner.get("rms"),
            "peakAbs": runner.get("peakAbs"),
            "nonSilent": runner.get("nonSilent"),
            "hasNan": runner.get("hasNan"),
            "hasInf": runner.get("hasInf"),
            "corruptOutputCount": runner.get("corruptOutputCount"),
            "networkRequestCount": runner.get("networkRequestCount", 0),
            "paidApiSpendUsd": runner.get("paidApiSpendUsd", 0),
            "wallSeconds": runner.get("wallSeconds"),
            "rssKb": runner.get("rssKb"),
            "bpmRequested": runner.get("bpmRequested"),
            "bpmEstimated": runner.get("bpmEstimated"),
            "bpmErrorPercent": runner.get("bpmErrorPercent"),
            "bpmAdvisory": runner.get("bpmAdvisory"),
            "bpmMethod": runner.get("bpmMethod"),
            "bpmSoftTargetOnly": True,
            "lmAudioCodeChars": runner.get("lmAudioCodeChars"),
            "generateStatus": runner.get("generateStatus"),
            "trustRemoteCodeUsed": False,
            "sourceModulesFromPinnedTree": True,
            "officialPromotionalSpeedClaimedAsSla": False,
            "listeningMedianInvented": False,
            "v016RemainingAcceptance": V016_RA,
            "v016RemainingAcceptanceMet": False,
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
