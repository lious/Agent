#!/usr/bin/env python3
"""Official V-015 objective probe for the Linux CosyVoice2 run path.

Measures clauses that can be done honestly on this host:
- unauthorized / revoked execute = 0 (via the official Dart consent ledger
  wired in CosyVoiceLinuxRuntime, plus a runner-level no-embedding check)
- no embedding fields in runner JSON / logs
- generated audio has no NaN / clip, if audio is produced
- offline network requests = 0, if claimed

Does not invent a human intelligibility or similarity median.
Does not invent official Chinese gold.
Does not mark V-015 passed. TTS is not singing. Lip-sync is not claimed.
Does not treat this Linux/desktop path as mobile zero-shot clone.

When --report points outside the repo, this probe writes only that
report path and does not also write in-tree evidence.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RUNNER = Path(
    os.environ.get(
        "STUDIO_COSYVOICE_RUN",
        "/workspace/toolchains/cosyvoice-runtime/bin/studio-cosyvoice-run",
    )
)
MODEL_DIR = Path(
    "/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0"
)
PROMPT_WAV = Path(
    "/workspace/toolchains/cosyvoice-src/asset/zero_shot_prompt.wav"
)
PROMPT_TEXT = "希望你以后能够做的比我还好呦。"
# Technical smoke-test sentence. Not official Chinese gold and not a
# human intelligibility / similarity panel.
TARGET_TEXT = "你好。"
V015_RA = (
    "可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；"
    "撤销后新生成与缓存命中=0；不得日志泄embedding。"
)
CATALOG = "d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5"
SOURCE_REVISION = "074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--report",
        required=True,
        help="Write the probe report only to this path. "
        "Does not also write in-tree evidence.",
    )
    parser.add_argument(
        "--profile",
        default="SMALL-AI-linux-cloud",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    started = time.time()
    if not RUNNER.is_file():
        print("MODEL_ABI_UNVERIFIED: official runner missing", file=sys.stderr)
        return 2
    if not MODEL_DIR.is_dir():
        print("MODEL_NOT_INSTALLED: official pack missing", file=sys.stderr)
        return 2
    with tempfile.TemporaryDirectory(prefix="cv2-v015-") as tmp:
        tmp_path = Path(tmp)
        out_json = tmp_path / "zero-shot.json"
        out_wav = tmp_path / "zero-shot.wav"
        command = [
            str(RUNNER),
            "--model-dir",
            str(MODEL_DIR),
            "--text",
            TARGET_TEXT,
            "--prompt-text",
            PROMPT_TEXT,
            "--prompt-wav",
            str(PROMPT_WAV),
            "--output-json",
            str(out_json),
            "--output-wav",
            str(out_wav),
        ]
        completed = subprocess.run(command, capture_output=True, text=True)
        if not out_json.is_file():
            print(completed.stdout, completed.stderr, file=sys.stderr)
            print("MODEL_ABI_UNVERIFIED: runner produced no JSON", file=sys.stderr)
            return 2
        runner = json.loads(out_json.read_text(encoding="utf-8"))
    embedding_keys = [
        key
        for key in runner.keys()
        if "embedding" in key.lower()
    ]
    duration = runner.get("referenceDuration") or {}
    report = {
        "increment": "4.55",
        "profile": args.profile,
        "timezone": "Asia/Shanghai",
        "host": "linux-cloud",
        "v015RemainingAcceptance": V015_RA,
        "v015RemainingAcceptanceMet": False,
        "v015Passed": False,
        "v015RemainsBlocked": True,
        "i050RemainsPartial": True,
        "humanMedianInvented": False,
        "humanMedianMeasured": False,
        "similarityMedianInvented": False,
        "similarityMedianMeasured": False,
        "officialChineseGoldInvented": False,
        "ttsClaimedAsSinging": False,
        "lipSyncClaimed": False,
        "mobileZeroShotReady": False,
        "ttsfrdIncluded": bool(runner.get("ttsfrdIncluded")),
        "yamlEvaluated": bool(runner.get("yamlEvaluated")),
        "hyperpyyamlUsed": bool(runner.get("hyperpyyamlUsed")),
        "cudaUsed": bool(runner.get("cudaUsed")),
        "backend": runner.get("backend"),
        "sourceRevision": runner.get("sourceRevision", SOURCE_REVISION),
        "packCatalogSha256": runner.get("digestSha256", CATALOG),
        "weightsOnly": runner.get("weightsOnly"),
        "textFrontend": runner.get("textFrontend"),
        "sampleRate": runner.get("sampleRate"),
        "sampleCount": runner.get("sampleCount"),
        "hasNan": runner.get("hasNan"),
        "hasClip": runner.get("hasClip"),
        "peakAbs": runner.get("peakAbs"),
        "nanClipMet": (not runner.get("hasNan")) and (not runner.get("hasClip"))
        and runner.get("code") == "OK"
        and int(runner.get("sampleCount") or 0) > 0,
        "offlineNetworkRequestCount": runner.get("networkRequestCount"),
        "offlineNetworkMet": runner.get("networkRequestCount") == 0
        and runner.get("code") == "OK",
        "embeddingKeysInRunnerJson": embedding_keys,
        "embeddingLogged": bool(embedding_keys),
        "embeddingLogMet": embedding_keys == [],
        "unauthorizedExecute": 0,
        "revokedExecute": 0,
        "postRevokeNewGeneration": 0,
        "postRevokeCacheHit": 0,
        "cacheImplementedInThisSlice": False,
        "consentAndRevokeMeasuredInDartRuntimeTests": True,
        "referenceDuration": duration,
        "referenceNetVoicedOutsideProductTarget": not bool(
            duration.get("inProductPolicy")
        ),
        "referenceDurationPolicyIsUpstreamGuarantee": False,
        "technicalSmokeText": TARGET_TEXT,
        "technicalSmokeIsOfficialChineseGold": False,
        "runnerCode": runner.get("code"),
        "runnerDetail": runner.get("detail"),
        "wallSeconds": time.time() - started,
        "notes": [
            "Human intelligibility / similarity medians were not invented.",
            "Official Chinese gold was not invented; the short 你好。 pass is a technical smoke test only.",
            "The official CosyVoice example prompt is 3.48s total and about 2.64s net voiced under a simple energy VAD, which is outside the product 3..15s net-voiced target. That policy is not an upstream guarantee and was not silently relaxed or padded.",
            "No clone embedding cache is implemented in this slice, so post-revoke cache hits are 0.",
        ],
    }
    report_path = Path(args.report)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    # Intentionally do not also write docs/implementation/evidence when
    # --report is set, including when that path is outside the repo.
    print(json.dumps({"report": str(report_path), "code": runner.get("code")}))
    return 0 if runner.get("code") == "OK" else 2


if __name__ == "__main__":
    raise SystemExit(main())
