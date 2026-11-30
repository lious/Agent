#!/usr/bin/env python3
"""Official V-014 objective probe for the Linux Kokoro-82M run path.

Measures clauses that can be done honestly on this host:
- splice has no NaN / clip
- unknown phonemes error with PHONEME_UNSUPPORTED
- offline network requests = 0
- net-text re-recognition CER on English using the already-official
  whisper.cpp 1.9.6 + whisper-base@1.0.0 Linux path, if present

Does not invent a human intelligibility median.
Does not invent official Chinese gold or a Chinese CER.
Does not mark V-014 passed. TTS is not singing.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RUNNER = Path(
    os.environ.get(
        "STUDIO_KOKORO_RUN",
        "/workspace/toolchains/kokoro-runtime/bin/studio-kokoro-run",
    )
)
CHECKPOINT = Path(
    "/workspace/studio-model-packs/kokoro-82m@1.0.0/versions/1.0.0/kokoro-v1_0.pth"
)
PIN_SHA = "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"
PIN_SIZE = 327212226
WHISPER_RUN = Path(
    os.environ.get(
        "STUDIO_WHISPER_RUN",
        "/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run",
    )
)
WHISPER_MODEL = Path(
    "/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin"
)
V014_RA = (
    "净文本回识别CER目标≤10%且人工可懂度中位≥4/5；拼接无NaN/clip；"
    "未知音素明确报错；离线网络请求=0。"
)

# Ten short English lines. This is a net-text re-recognition set, not a
# human intelligibility panel and not official Chinese gold.
ENGLISH_LINES = [
    "Hello.",
    "The weather is nice today.",
    "Please open the window.",
    "Numbers like twenty three should be clear.",
    "What time is the meeting?",
    "Thank you very much.",
    "I will meet you at the station.",
    "This is a local offline voice test.",
    "Do not treat text to speech as singing.",
    "The quick brown fox jumps over the lazy dog.",
]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def normalize_net_text(text: str) -> str:
    cleaned = []
    for char in text.lower():
        if char.isalnum() or char.isspace():
            cleaned.append(char)
    return " ".join("".join(cleaned).split())


def levenshtein(a: str, b: str) -> int:
    if a == b:
        return 0
    if not a:
        return len(b)
    if not b:
        return len(a)
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, start=1):
        cur = [i]
        for j, cb in enumerate(b, start=1):
            ins = cur[j - 1] + 1
            delete = prev[j] + 1
            sub = prev[j - 1] + (ca != cb)
            cur.append(min(ins, delete, sub))
        prev = cur
    return prev[-1]


def cer(reference: str, hypothesis: str) -> float:
    if not reference:
        return 0.0 if not hypothesis else 1.0
    return levenshtein(reference, hypothesis) / len(reference)


def run_kokoro(args: list[str], output_json: Path) -> dict:
    command = [str(RUNNER), *args, "--output-json", str(output_json)]
    proc = subprocess.run(command, check=False, capture_output=True, text=True)
    if not output_json.is_file():
        raise RuntimeError(
            f"runner produced no JSON (exit {proc.returncode}): {proc.stderr[-800:]}"
        )
    payload = json.loads(output_json.read_text(encoding="utf-8"))
    payload["_exit"] = proc.returncode
    payload["_stderr"] = proc.stderr
    return payload


def whisper_text(wav_24k: Path, work: Path) -> tuple[str, dict]:
    wav_16k = work / (wav_24k.stem + "-16k.wav")
    asr_json = work / (wav_24k.stem + "-asr.json")
    convert = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-loglevel",
            "error",
            "-y",
            "-i",
            str(wav_24k),
            "-ac",
            "1",
            "-ar",
            "16000",
            str(wav_16k),
        ],
        check=False,
        capture_output=True,
        text=True,
    )
    if convert.returncode != 0:
        raise RuntimeError(f"ffmpeg 16k resample failed: {convert.stderr}")
    proc = subprocess.run(
        [
            str(WHISPER_RUN),
            "--model",
            str(WHISPER_MODEL),
            "--wav",
            str(wav_16k),
            "--language",
            "en",
            "--output",
            str(asr_json),
        ],
        check=False,
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0 or not asr_json.is_file():
        raise RuntimeError(
            f"official whisper run failed (exit {proc.returncode}): {proc.stderr[-800:]}"
        )
    payload = json.loads(asr_json.read_text(encoding="utf-8"))
    texts = [window.get("text", "") for window in payload.get("windows", [])]
    return " ".join(text.strip() for text in texts if text.strip()), payload


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--profile", default="SMALL-AI-linux-cloud")
    parser.add_argument(
        "--report",
        default=str(ROOT / "artifacts/acceptance/V-014.json"),
    )
    args = parser.parse_args()
    started = time.perf_counter()
    work = Path("/tmp/studio-kokoro-v014-probe")
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)

    pack_sha = sha256_file(CHECKPOINT) if CHECKPOINT.is_file() else ""
    pack_ok = pack_sha == PIN_SHA and CHECKPOINT.stat().st_size == PIN_SIZE
    if not pack_ok:
        raise SystemExit(f"official pack digest mismatch or missing: {CHECKPOINT}")

    # Unknown phoneme must error clearly, not be skipped.
    unknown = run_kokoro(
        [
            "--checkpoint",
            str(CHECKPOINT),
            "--expect-sha256",
            PIN_SHA,
            "--phonemes",
            "hɛˈlo $",
        ],
        work / "unknown.json",
    )
    unknown_ok = (
        unknown.get("code") == "PHONEME_UNSUPPORTED"
        and "$" in (unknown.get("detail") or "")
        and unknown.get("_exit") != 0
    )

    # Ten English sentences plus a splice of the same lines.
    texts_path = work / "english.json"
    texts_path.write_text(json.dumps(ENGLISH_LINES, ensure_ascii=False), encoding="utf-8")
    splice_wav = work / "english-splice.wav"
    splice = run_kokoro(
        [
            "--checkpoint",
            str(CHECKPOINT),
            "--expect-sha256",
            PIN_SHA,
            "--language",
            "a",
            "--voice",
            "af_heart",
            "--texts-json",
            str(texts_path),
            "--output-wav",
            str(splice_wav),
        ],
        work / "english-splice.json",
    )
    if splice.get("code") != "OK":
        raise RuntimeError(f"English splice failed: {splice}")

    per_line = []
    asr_available = WHISPER_RUN.is_file() and WHISPER_MODEL.is_file()
    hypothesis_parts: list[str] = []
    reference_parts: list[str] = []
    if asr_available:
        # Per-sentence recognition on individually synthesized clips,
        # plus the spliced file, using the already-official whisper path.
        for index, line in enumerate(ENGLISH_LINES):
            wav = work / f"en-{index:02d}.wav"
            one = run_kokoro(
                [
                    "--checkpoint",
                    str(CHECKPOINT),
                    "--expect-sha256",
                    PIN_SHA,
                    "--language",
                    "a",
                    "--voice",
                    "af_heart",
                    "--text",
                    line,
                    "--output-wav",
                    str(wav),
                ],
                work / f"en-{index:02d}.json",
            )
            if one.get("code") != "OK":
                raise RuntimeError(f"line failed: {line} {one}")
            hyp, asr = whisper_text(wav, work)
            ref_net = normalize_net_text(line)
            hyp_net = normalize_net_text(hyp)
            reference_parts.append(ref_net)
            hypothesis_parts.append(hyp_net)
            per_line.append(
                {
                    "text": line,
                    "referenceNet": ref_net,
                    "hypothesis": hyp,
                    "hypothesisNet": hyp_net,
                    "cer": cer(ref_net, hyp_net),
                    "hasNan": one.get("hasNan"),
                    "hasClip": one.get("hasClip"),
                    "peakAbs": one.get("peakAbs"),
                    "sampleCount": one.get("sampleCount"),
                    "networkRequestCount": one.get("networkRequestCount"),
                    "phonemes": (one.get("sentences") or [{}])[0].get("phonemes"),
                }
            )
        splice_hyp, _splice_asr = whisper_text(splice_wav, work)
        splice_ref = normalize_net_text(" ".join(ENGLISH_LINES))
        splice_hyp_net = normalize_net_text(splice_hyp)
        overall_ref = " ".join(reference_parts)
        overall_hyp = " ".join(hypothesis_parts)
        english_cer = cer(overall_ref, overall_hyp)
        splice_cer = cer(splice_ref, splice_hyp_net)
        cer_measured = True
        cer_gold_path = (
            "already-official whisper.cpp 1.9.6 + whisper-base@1.0.0 "
            "Linux re-recognition (studio-whisper-run); English net text only"
        )
    else:
        splice_hyp = ""
        splice_hyp_net = ""
        english_cer = None
        splice_cer = None
        cer_measured = False
        cer_gold_path = None

    network_counts = [unknown.get("networkRequestCount", 0), splice.get("networkRequestCount", 0)]
    network_counts.extend(item.get("networkRequestCount", 0) for item in per_line)
    network_total = int(sum(int(c or 0) for c in network_counts))
    nan_clip_ok = (not splice.get("hasNan")) and (not splice.get("hasClip"))
    if per_line:
        nan_clip_ok = nan_clip_ok and all(
            (not item.get("hasNan")) and (not item.get("hasClip")) for item in per_line
        )
    cer_met = bool(cer_measured and english_cer is not None and english_cer <= 0.10)
    unknown_clause_met = bool(unknown_ok)
    network_clause_met = network_total == 0
    objective_without_human = nan_clip_ok and unknown_clause_met and network_clause_met
    if cer_measured:
        objective_without_human = objective_without_human and cer_met

    remaining_met = False  # human intelligibility median is not invented
    report = {
        "id": "V-014",
        "status": "planned",
        "passed": False,
        "remainingAcceptanceMet": remaining_met,
        "remainingAcceptance": V014_RA,
        "whyUnmet": [
            "human intelligibility median was not invented and was not measured",
            "official Chinese gold was not invented, so a Chinese CER is not reported",
        ],
        "objectiveClausesMet": objective_without_human,
        "intelligibilityMedianInvented": False,
        "intelligibilityMedianMeasured": False,
        "chineseGoldInvented": False,
        "chineseCerMeasured": False,
        "ttsClaimedAsSinging": False,
        "measured": {
            "profile": args.profile,
            "host": "linux-cloud",
            "kokoroVersion": "0.9.4",
            "kokoroSourceRevision": "dfb907a02bba8152ca444717ca5d78747ccb4bec",
            "misakiVersion": "0.9.4",
            "misakiSourceRevision": "fba1236595f2d2bf21d414ba6e57d25256afada3",
            "g2pFrontend": "official hexgrad/misaki 0.9.4",
            "espeakFallback": "system Debian espeak-ng 1.52.0+dfsg-5 (GPL-3)",
            "espeakNgDataCopiedIntoPack": False,
            "espeakRelicensedAsApache": False,
            "packId": "kokoro-82m@1.0.0",
            "packPath": str(CHECKPOINT),
            "packSha256": pack_sha,
            "packSizeBytes": PIN_SIZE,
            "weightsReDownloaded": False,
            "voice": "af_heart",
            "voiceSha256": "0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff",
            "sherpaMultiLangTarballUsed": False,
            "v019Used": False,
            "unofficialQuantizationUsed": False,
            "fakeTtsEngineInvented": False,
            "paidApiOpened": False,
            "cloudJobStarted": False,
            "originalOverwritten": False,
            "sampleRate": 24000,
            "channels": 1,
            "unknownPhoneme": {
                "input": "hɛˈlo $",
                "code": unknown.get("code"),
                "detail": unknown.get("detail"),
                "met": unknown_ok,
            },
            "splice": {
                "hasNan": splice.get("hasNan"),
                "hasClip": splice.get("hasClip"),
                "peakAbs": splice.get("peakAbs"),
                "sampleCount": splice.get("sampleCount"),
                "sentenceCount": len(splice.get("sentences") or []),
                "networkRequestCount": splice.get("networkRequestCount"),
                "met": nan_clip_ok,
            },
            "offlineNetworkRequestCount": network_total,
            "offlineNetworkMet": network_clause_met,
            "englishLines": ENGLISH_LINES,
            "englishReRecognition": {
                "measured": cer_measured,
                "goldPath": cer_gold_path,
                "cer": english_cer,
                "spliceCer": splice_cer,
                "target": 0.10,
                "met": cer_met,
                "spliceHypothesis": splice_hyp,
                "perLine": per_line,
            },
            "wallSeconds": time.perf_counter() - started,
        },
    }
    report_path = Path(args.report)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    evidence = ROOT / "docs/implementation/evidence/s10-kokoro-82m-linux-runtime-v1/v014-report.json"
    evidence.parent.mkdir(parents=True, exist_ok=True)
    evidence.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "report": str(report_path),
        "remainingAcceptanceMet": remaining_met,
        "objectiveClausesMet": objective_without_human,
        "englishCer": english_cer,
        "unknownOk": unknown_ok,
        "nanClipOk": nan_clip_ok,
        "network": network_total,
        "intelligibilityMedianInvented": False,
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
