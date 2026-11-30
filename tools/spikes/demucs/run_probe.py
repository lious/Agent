#!/usr/bin/env python3
"""Official V-010 objective probe for the Linux htdemucs run path.

Builds a constructed-truth known mix (synthetic drums/bass/other plus an
espeak-ng vocal), runs official studio-demucs-run, and records SI-SDR
improvement, NaN/clip absence, and residual reconstruction relative RMS.
The 10-clip subjective median is not invented.
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import struct
import subprocess
import sys
import time
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
RUNNER = Path(__file__).resolve().with_name("studio_demucs_run.py")
PYTHON = Path(os.environ.get("STUDIO_DEMUCS_PYTHON", "/workspace/toolchains/demucs-runtime/bin/python"))
CHECKPOINT = Path(
    "/workspace/studio-model-packs/demucs-htdemucs@1.0.0/versions/1.0.0/955717e8-8726e21a.th"
)
PIN_SHA = "8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4"
SR = 44100
SOURCES = ["drums", "bass", "other", "vocals"]
REMAINING = (
    "已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；"
    "含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。"
)
VOICE_TEXT = (
    "Fellow musicians, this is a constructed vocal line for a known mix, "
    "counted one two three four five six."
)


def write_f32_wav(path: Path, pcm: np.ndarray, samplerate: int = SR) -> None:
    frames = np.ascontiguousarray(pcm.T, dtype="<f4").tobytes()
    header = struct.pack(
        "<4sI4s4sIHHIIHH4sI",
        b"RIFF",
        36 + len(frames),
        b"WAVE",
        b"fmt ",
        16,
        3,
        pcm.shape[0],
        samplerate,
        samplerate * pcm.shape[0] * 4,
        pcm.shape[0] * 4,
        32,
        b"data",
        len(frames),
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(header + frames)


def read_f32_wav(path: Path) -> np.ndarray:
    raw = path.read_bytes()
    channels = int.from_bytes(raw[22:24], "little")
    return np.frombuffer(raw[44:], dtype="<f4").reshape(-1, channels).T


def si_sdr(est: np.ndarray, ref: np.ndarray, eps: float = 1e-12) -> float:
    ref_v = ref.reshape(-1).astype(np.float64)
    est_v = est.reshape(-1).astype(np.float64)
    ref_v = ref_v - ref_v.mean()
    est_v = est_v - est_v.mean()
    scale = np.dot(est_v, ref_v) / (np.dot(ref_v, ref_v) + eps)
    target = scale * ref_v
    noise = est_v - target
    return float(10 * np.log10((np.dot(target, target) + eps) / (np.dot(noise, noise) + eps)))


def _stereo(mono: np.ndarray, left: float, right: float) -> np.ndarray:
    return np.stack([mono * left, mono * right], axis=0)


def _exp_burst(n: int, times, freq: float, decay: float, amp: float, kind: str, rng: np.random.Generator) -> np.ndarray:
    y = np.zeros(n, dtype=np.float64)
    for t0 in times:
        i0 = int(t0 * SR)
        if i0 >= n:
            continue
        if kind == "sine":
            length = min(n - i0, int(SR * 0.4))
            tau = np.arange(length) / SR
            y[i0 : i0 + length] += amp * np.exp(-tau / decay) * np.sin(2 * np.pi * freq * tau)
        elif kind == "snare":
            length = min(n - i0, int(0.18 * SR))
            env = np.exp(-np.arange(length) / SR / decay)
            y[i0 : i0 + length] += amp * env * rng.standard_normal(length)
        elif kind == "hat":
            length = min(n - i0, int(0.04 * SR))
            env = np.exp(-np.arange(length) / SR / decay)
            noise = rng.standard_normal(length)
            y[i0 : i0 + length] += amp * env * np.diff(noise, prepend=0)
    return y


def synthesize_known_mix(work: Path, duration: float = 9.0) -> dict[str, np.ndarray]:
    n = int(SR * duration)
    rng = np.random.default_rng(20261130)
    beats = np.arange(0, duration, 0.5)
    kicks = beats[::2]
    snares = beats[1::2]
    hats = np.arange(0, duration, 0.25)
    kick = (
        _exp_burst(n, kicks, 55, 0.08, 0.9, "sine", rng)
        + _exp_burst(n, kicks, 80, 0.05, 0.4, "sine", rng)
    )
    for t0 in kicks:
        i0 = int(t0 * SR)
        if i0 < n:
            length = min(80, n - i0)
            kick[i0 : i0 + length] += 0.5 * np.linspace(1, 0, length)
    snare = _exp_burst(n, snares, 180, 0.05, 0.45, "snare", rng)
    hat = _exp_burst(n, hats, 8000, 0.01, 0.12, "hat", rng)
    drums = kick + snare + hat

    notes = [41.2, 41.2, 49.0, 55.0, 41.2, 36.7, 41.2, 55.0, 41.2]
    bass = np.zeros(n, dtype=np.float64)
    step = duration / len(notes)
    for index, freq in enumerate(notes):
        start = int(index * step * SR)
        end = min(n, int((index + 0.85) * step * SR))
        tau = np.arange(end - start) / SR
        env = np.sin(np.pi * np.clip(tau / tau[-1], 0, 1)) ** 0.4 if len(tau) > 1 else tau
        sig = (
            np.sin(2 * np.pi * freq * tau)
            + 0.25 * np.sin(2 * np.pi * 2 * freq * tau)
            + 0.08 * np.sin(2 * np.pi * 3 * freq * tau)
        )
        bass[start:end] += 0.7 * env * sig

    chords = [
        [196.0, 247.0, 294.0],
        [175.0, 220.0, 262.0],
        [196.0, 247.0, 311.0],
        [165.0, 196.0, 247.0],
    ]
    other = np.zeros(n, dtype=np.float64)
    cstep = duration / len(chords)
    for index, freqs in enumerate(chords):
        start = int(index * cstep * SR)
        length = min(n - start, int(cstep * SR))
        tau = np.arange(length) / SR
        env = np.exp(-tau / 0.7)
        for freq in freqs:
            other[start : start + length] += 0.18 * env * np.sin(2 * np.pi * freq * tau + 0.1 * index)
            other[start : start + length] += 0.04 * env * np.sin(2 * np.pi * 2 * freq * tau)

    voice_wav = work / "espeak-voice.wav"
    subprocess.check_call(
        ["espeak-ng", "-v", "en-us", "-s", "140", "-p", "40", "-w", str(voice_wav), VOICE_TEXT]
    )
    raw = subprocess.check_output(
        [
            "ffmpeg",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(voice_wav),
            "-ac",
            "1",
            "-ar",
            str(SR),
            "-f",
            "f32le",
            "-acodec",
            "pcm_f32le",
            "pipe:1",
        ]
    )
    voice = np.frombuffer(raw, dtype="<f4").astype(np.float64)
    padded = np.zeros(n, dtype=np.float64)
    padded[: min(n, voice.size)] = voice[:n]
    peak = np.max(np.abs(padded)) or 1.0
    voice = 0.55 * padded / peak

    stems = {
        "drums": _stereo(drums, 1.0, 0.95),
        "bass": _stereo(bass, 0.95, 1.0),
        "other": _stereo(other, 1.05, 0.9),
        "vocals": _stereo(voice, 1.0, 1.02),
    }
    mix = sum(stems.values())
    scale = 0.8 / max(float(np.max(np.abs(mix))), 1e-8)
    stems = {name: (pcm * scale).astype(np.float32) for name, pcm in stems.items()}
    mix = (mix * scale).astype(np.float32)
    return {"mix": mix, **stems}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--profile", default="SMALL-AI-linux-cloud")
    parser.add_argument("--report", required=True)
    parser.add_argument("--work", default=None)
    args = parser.parse_args()
    report_path = Path(args.report)
    work = Path(args.work) if args.work else Path("artifacts/acceptance/v010-gold")
    if not work.is_absolute():
        work = ROOT / work
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True, exist_ok=True)

    stems = synthesize_known_mix(work)
    mix_path = work / "known-mix.wav"
    write_f32_wav(mix_path, stems["mix"])
    refs_dir = work / "refs"
    for name in SOURCES:
        write_f32_wav(refs_dir / f"{name}.wav", stems[name])

    out_dir = work / "estimates"
    out_json = work / "runner.json"
    started = time.perf_counter()
    proc = subprocess.run(
        [
            str(PYTHON),
            str(RUNNER),
            "--checkpoint",
            str(CHECKPOINT),
            "--expect-sha256",
            PIN_SHA,
            "--wav",
            str(mix_path),
            "--output-json",
            str(out_json),
            "--output-dir",
            str(out_dir),
            "--segment",
            "6",
            "--overlap",
            "0.25",
            "--shifts",
            "0",
            "--stems",
            "four",
        ],
        check=False,
        cwd=str(ROOT),
    )
    wall = time.perf_counter() - started
    if not out_json.is_file():
        raise SystemExit(f"runner produced no json (exit {proc.returncode})")
    runner = json.loads(out_json.read_text())
    mix = stems["mix"]
    audio_seconds = mix.shape[-1] / SR
    per_stem = {}
    improves = []
    for name in SOURCES:
        estimate = read_f32_wav(out_dir / f"{name}.wav")
        est_sdr = si_sdr(estimate, stems[name])
        mix_sdr = si_sdr(mix, stems[name])
        improve = est_sdr - mix_sdr
        improves.append(improve)
        per_stem[name] = {
            "siSdrDb": est_sdr,
            "mixtureSiSdrDb": mix_sdr,
            "siSdrImprovementDb": improve,
            "estimatePeak": float(np.max(np.abs(estimate))),
        }
    mean_improve = float(np.mean(improves))
    min_improve = float(np.min(improves))
    no_nan = runner.get("hasNan") is False and runner.get("code") == "OK"
    no_clip = runner.get("hasClip") is False and runner.get("code") == "OK"
    recon_raw = runner.get("reconstructionWithResidualRelativeRms")
    recon = float(recon_raw) if recon_raw is not None else 1e9
    length_ok = runner.get("inputSampleCount") == runner.get("outputSampleCount") == mix.shape[-1]
    original_ok = bool(runner.get("originalStillPresent")) and mix_path.is_file()
    si_sdr_met = mean_improve >= 3.0 and min_improve >= 3.0
    recon_met = recon <= 1e-5
    objective_met = bool(si_sdr_met and no_nan and no_clip and recon_met and length_ok and proc.returncode == 0)
    why = []
    if not si_sdr_met:
        why.append(
            f"known-mix SI-SDR improvement was mean {mean_improve:.3f} dB / "
            f"min {min_improve:.3f} dB (target ≥ 3 dB on each stem and the mean)"
        )
    if not (no_nan and no_clip):
        why.append("output contained NaN or clip, or the official runner did not finish with code OK")
    if not recon_met:
        why.append(f"reconstruction-with-residual relative RMS was {recon} (target ≤ 1e-5)")
    why.append("10-clip subjective median was not invented and was not measured")
    remaining_acceptance_met = False  # subjective clause cannot be invented
    report = {
        "id": "V-010",
        "status": "blocked",
        "passed": False,
        "remainingAcceptanceMet": remaining_acceptance_met,
        "remainingAcceptance": REMAINING,
        "whyUnmet": why,
        "objectiveClausesMet": objective_met,
        "subjectiveMedianInvented": False,
        "subjectiveMedianMeasured": False,
        "measured": {
            "profile": args.profile,
            "host": "linux-cloud",
            "demucsVersion": "4.0.1",
            "demucsSourceRevision": "ef66d254cd6d558e207eeff2c4b8d053db2e77dd",
            "torchVersion": None,
            "packId": "demucs-htdemucs@1.0.0",
            "packPath": str(CHECKPOINT),
            "packSha256": PIN_SHA,
            "packSizeBytes": 84141911,
            "weightsReDownloaded": False,
            "htdemucsFtBagUsed": False,
            "unofficialQuantizationUsed": False,
            "crossBackendBitExactClaimed": False,
            "paidApiOpened": False,
            "cloudJobStarted": False,
            "originalOverwritten": not original_ok,
            "segmentSeconds": 6.0,
            "segmentCapSeconds": 7.8,
            "overlap": 0.25,
            "shifts": 0,
            "sampleRate": SR,
            "channels": 2,
            "knownMix": {
                "kind": "constructed-truth",
                "durationSeconds": audio_seconds,
                "materials": (
                    "synthetic drums (kick/snare/hat), monophonic low bass, "
                    "mid plucked chords, and an espeak-ng en-us vocal; mixed "
                    "with one shared scale so the four stems are known"
                ),
                "espeakNgVoice": "en-us",
                "peak": float(np.max(np.abs(mix))),
            },
            "siSdrImprovementDbMean": mean_improve,
            "siSdrImprovementDbMin": min_improve,
            "siSdrImprovementTargetDb": 3.0,
            "siSdrImprovementMet": si_sdr_met,
            "stems": per_stem,
            "hasNan": runner.get("hasNan"),
            "hasClip": runner.get("hasClip"),
            "residualRelativeRms": runner.get("residualRelativeRms"),
            "residualIsZeroClaimed": False,
            "reconstructionWithResidualRelativeRms": recon,
            "reconstructionTarget": 1e-5,
            "reconstructionMet": recon_met,
            "inputSampleCount": runner.get("inputSampleCount"),
            "outputSampleCount": runner.get("outputSampleCount"),
            "lengthPreserved": length_ok,
            "wallSeconds": wall,
            "rtf": wall / audio_seconds if audio_seconds else None,
            "runnerCode": runner.get("code"),
            "runnerExit": proc.returncode,
            "normalization": runner.get("normalization"),
        },
    }
    try:
        sys.path.insert(0, str(PYTHON.parent))
        import torch  # type: ignore

        report["measured"]["torchVersion"] = torch.__version__
    except Exception:
        try:
            out = subprocess.check_output(
                [str(PYTHON), "-c", "import torch; print(torch.__version__)"],
                text=True,
            ).strip()
            report["measured"]["torchVersion"] = out
        except Exception:
            report["measured"]["torchVersion"] = "unknown"
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({
        "report": str(report_path),
        "objectiveClausesMet": objective_met,
        "remainingAcceptanceMet": False,
        "siSdrImprovementDbMean": mean_improve,
        "reconstructionWithResidualRelativeRms": recon,
        "hasNan": runner.get("hasNan"),
        "hasClip": runner.get("hasClip"),
    }, indent=2))
    return 0 if proc.returncode == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
