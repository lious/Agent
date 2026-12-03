#!/usr/bin/env python3
"""Local open-source voice denoise / enhance runner (Increment 8.02).

Uses FFmpeg's `arnndn` filter with a real Xiph RNNoise `.rnnn` weight file
cached outside the git repository (default: /workspace/models/audio).
`performsModelInference` is true only when that recurrent model actually ran.

Weights must never be committed. This script does not invent a successful
inference report if the model, ffmpeg, or input audio is missing.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import subprocess
import sys
import tempfile
import urllib.request
import wave
from pathlib import Path
from typing import Any


DEFAULT_MODEL_DIR = "/workspace/models/audio"
DEFAULT_VENV_PYTHON = "/workspace/venv-audio/bin/python"
DEFAULT_MODEL_ID = "std"

# Official RNNoise weights for FFmpeg arnndn. SHA-256 is of the published file.
MODELS: dict[str, dict[str, str]] = {
    "std": {
        "filename": "std.rnnn",
        "url": "https://raw.githubusercontent.com/richardpl/arnndn-models/master/std.rnnn",
        "sha256": "6b8943dc4a9b6b24425873992a44f29c0577503276456af46a8854774faeb294",
        "engineId": "ffmpeg-arnndn-xiph-rnnoise-std",
        "source": "richardpl/arnndn-models std.rnnn, originally bundled with Xiph RNNoise",
        "license": "BSD-3-Clause (Xiph RNNoise)",
    },
    "sh": {
        "filename": "sh.rnnn",
        "url": "https://raw.githubusercontent.com/GregorR/rnnoise-models/master/somnolent-hogwash-2018-09-01/sh.rnnn",
        "sha256": "70bb6685eb0c2a1d18e2918dca3fbfbd39317010b1802eb1b6ea73a92f3fdec0",
        "engineId": "ffmpeg-arnndn-rnnoise-somnolent-hogwash",
        "source": "GregorR/rnnoise-models somnolent-hogwash-2018-09-01/sh.rnnn",
        "license": "See GregorR/rnnoise-models README (community RNNoise-nu weights)",
    },
}

# FFmpeg 7.1 arnndn mix=1 is the fully denoised RNN output (empirically
# verified on this toolchain). mix=0 leaves the input unchanged. Some
# secondary docs describe the polarity backwards; we follow the binary.
PRESETS: dict[str, dict[str, Any]] = {
    "podcast": {
        "id": "podcast",
        "label": "播客口播",
        "highpassHz": 80,
        "denoiseMix": 1.0,
        "presenceHz": 3500,
        "presenceGainDb": 2.0,
        "presenceQ": 1.2,
        "compressorThresholdDb": -18.0,
        "compressorRatio": 2.5,
        "compressorAttackMs": 8.0,
        "compressorReleaseMs": 80.0,
        "makeupDb": 2.0,
        "limiterCeiling": 0.95,
        "afftdnNr": 18.0,
        "afftdnNf": -40.0,
    },
    "outdoor_interview": {
        "id": "outdoor_interview",
        "label": "户外采访",
        "highpassHz": 120,
        "denoiseMix": 1.0,
        "presenceHz": 3500,
        "presenceGainDb": 1.5,
        "presenceQ": 1.2,
        "compressorThresholdDb": -16.0,
        "compressorRatio": 3.0,
        "compressorAttackMs": 6.0,
        "compressorReleaseMs": 60.0,
        "makeupDb": 3.0,
        "limiterCeiling": 0.95,
        "afftdnNr": 24.0,
        "afftdnNf": -35.0,
    },
    "strong_denoise": {
        "id": "strong_denoise",
        "label": "强力降噪",
        "highpassHz": 150,
        "denoiseMix": 1.0,
        "presenceHz": 4000,
        "presenceGainDb": 1.0,
        "presenceQ": 1.0,
        "compressorThresholdDb": -14.0,
        "compressorRatio": 4.0,
        "compressorAttackMs": 5.0,
        "compressorReleaseMs": 50.0,
        "makeupDb": 3.0,
        "limiterCeiling": 0.95,
        "afftdnNr": 30.0,
        "afftdnNf": -32.0,
    },
    "light_fidelity": {
        "id": "light_fidelity",
        "label": "轻度保真",
        "highpassHz": 60,
        "denoiseMix": 0.65,
        "presenceHz": 3500,
        "presenceGainDb": 0.8,
        "presenceQ": 1.2,
        "compressorThresholdDb": -20.0,
        "compressorRatio": 1.5,
        "compressorAttackMs": 12.0,
        "compressorReleaseMs": 120.0,
        "makeupDb": 1.0,
        "limiterCeiling": 0.98,
        "afftdnNr": 10.0,
        "afftdnNf": -50.0,
    },
}


def _err(code: str, message: str, **extra: Any) -> int:
    payload: dict[str, Any] = {
        "ok": False,
        "engineId": extra.pop("engineId", ""),
        "performsModelInference": False,
        "noiseFloorReductionDb": 0.0,
        "sampleRate": extra.pop("sampleRate", 0),
        "durationSec": extra.pop("durationSec", 0.0),
        "channels": extra.pop("channels", 0),
        "preset": extra.pop("preset", ""),
        "outputPath": extra.pop("outputPath", ""),
        "errorCode": code,
        "message": message,
    }
    payload.update(extra)
    print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    return 1


def _sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _escape_filter_path(path: str) -> str:
    escaped = path.replace("\\", "\\\\").replace("'", "\\'").replace(":", "\\:")
    return f"'{escaped}'"


def _run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, capture_output=True, text=True)


def _ffmpeg_available(ffmpeg: str) -> bool:
    try:
        proc = _run([ffmpeg, "-version"])
        return proc.returncode == 0
    except OSError:
        return False


def _filter_available(ffmpeg: str, name: str) -> bool:
    proc = _run([ffmpeg, "-hide_banner", "-filters"])
    if proc.returncode != 0:
        return False
    for line in proc.stdout.splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[1] == name:
            return True
    return False


def _download_model(meta: dict[str, str], dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".partial")
    with urllib.request.urlopen(meta["url"], timeout=60) as resp:
        data = resp.read()
    tmp.write_bytes(data)
    digest = hashlib.sha256(data).hexdigest()
    if digest != meta["sha256"]:
        tmp.unlink(missing_ok=True)
        raise RuntimeError(
            f"SHA-256 mismatch for {dest.name}: got {digest}, expected {meta['sha256']}"
        )
    tmp.replace(dest)


def _resolve_model(
    model_dir: Path, model_id: str, download: bool
) -> tuple[Path, dict[str, str]]:
    if model_id not in MODELS:
        raise ValueError(f"unknown model id: {model_id}")
    meta = MODELS[model_id]
    path = model_dir / meta["filename"]
    if path.is_file():
        digest = _sha256_file(path)
        if digest != meta["sha256"]:
            raise RuntimeError(
                f"cached model SHA-256 mismatch for {path}: {digest} "
                f"(expected {meta['sha256']})"
            )
        return path, meta
    if download:
        _download_model(meta, path)
        return path, meta
    raise FileNotFoundError(str(path))


def _probe(ffmpeg: str, path: Path) -> dict[str, Any]:
    ffprobe = "ffprobe"
    ffmpeg_path = Path(ffmpeg)
    if ffmpeg_path.name == "ffmpeg":
        sibling = ffmpeg_path.with_name("ffprobe")
        if sibling.exists():
            ffprobe = str(sibling)
    cmd = [
        ffprobe,
        "-v",
        "error",
        "-select_streams",
        "a:0",
        "-show_entries",
        "stream=sample_rate,channels,duration:format=duration",
        "-of",
        "json",
        str(path),
    ]
    proc = _run(cmd)
    if proc.returncode != 0:
        raise RuntimeError(proc.stderr[-2000:] if proc.stderr else "ffprobe failed")
    data = json.loads(proc.stdout)
    streams = data.get("streams") or []
    stream = streams[0] if streams else {}
    fmt = data.get("format") or {}
    rate = int(stream.get("sample_rate") or 0)
    channels = int(stream.get("channels") or 0)
    duration = stream.get("duration") or fmt.get("duration") or 0
    return {
        "sampleRate": rate,
        "channels": channels,
        "durationSec": float(duration),
    }


def _decode_pcm16_wav(ffmpeg: str, src: Path, dst: Path) -> None:
    proc = _run(
        [
            ffmpeg,
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(src),
            "-c:a",
            "pcm_s16le",
            str(dst),
        ]
    )
    if proc.returncode != 0:
        raise RuntimeError(proc.stderr[-2000:] if proc.stderr else "ffmpeg decode failed")


def _noise_floor_dbfs(wav_path: Path, frame_ms: float = 50.0, percentile: float = 10.0) -> float:
    with wave.open(str(wav_path), "rb") as handle:
        if handle.getsampwidth() != 2:
            raise RuntimeError(f"expected 16-bit PCM in {wav_path}")
        sr = handle.getframerate()
        ch = handle.getnchannels()
        raw = handle.readframes(handle.getnframes())
    import numpy as np

    samples = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    if ch > 1:
        samples = samples.reshape(-1, ch).mean(axis=1)
    frame = max(1, int(sr * frame_ms / 1000.0))
    if samples.size < frame:
        energy = float(np.sqrt(np.mean(samples * samples) + 1e-24))
        return 20.0 * math.log10(energy)
    floors = []
    for start in range(0, samples.size - frame + 1, frame):
        seg = samples[start : start + frame]
        energy = float(np.sqrt(np.mean(seg * seg) + 1e-24))
        floors.append(20.0 * math.log10(energy))
    return float(np.percentile(np.asarray(floors, dtype=np.float64), percentile))


def _scaled_preset(preset_id: str, strength: float) -> dict[str, Any]:
    base = PRESETS[preset_id]
    strength = max(0.0, min(1.0, strength))
    return {
        **base,
        "denoiseMix": float(base["denoiseMix"]) * strength,
        "presenceGainDb": float(base["presenceGainDb"]) * strength,
        "compressorRatio": 1.0 + (float(base["compressorRatio"]) - 1.0) * strength,
        "makeupDb": float(base["makeupDb"]) * strength,
        "afftdnNr": float(base["afftdnNr"]) * max(strength, 0.25),
    }


def _voice_chain(
    scaled: dict[str, Any],
    *,
    model_path: Path | None,
    use_arnndn: bool,
) -> str:
    parts = [f"highpass=f={int(scaled['highpassHz'])}"]
    if use_arnndn and model_path is not None:
        mix = max(0.0, min(1.0, float(scaled["denoiseMix"])))
        parts.append(f"arnndn=m={_escape_filter_path(str(model_path))}:mix={mix:.4f}")
    else:
        nr = max(0.01, min(97.0, float(scaled["afftdnNr"])))
        nf = float(scaled["afftdnNf"])
        parts.append(f"afftdn=nr={nr:.2f}:nf={nf:.2f}:nt=w")
    parts.append(
        "equalizer=f={hz}:t=q:w={q}:g={g:.3f}".format(
            hz=int(scaled["presenceHz"]),
            q=float(scaled["presenceQ"]),
            g=float(scaled["presenceGainDb"]),
        )
    )
    parts.append(
        "acompressor=threshold={thr}dB:ratio={ratio:.3f}:attack={atk}:release={rel}:makeup={makeup:.3f}".format(
            thr=float(scaled["compressorThresholdDb"]),
            ratio=float(scaled["compressorRatio"]),
            atk=float(scaled["compressorAttackMs"]),
            rel=float(scaled["compressorReleaseMs"]),
            makeup=float(scaled["makeupDb"]),
        )
    )
    parts.append(f"alimiter=limit={float(scaled['limiterCeiling']):.3f}")
    return ",".join(parts)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Local RNNoise voice denoise / enhance (FFmpeg arnndn)"
    )
    parser.add_argument("--input", required=True, help="Input audio path")
    parser.add_argument("--output", required=True, help="Output WAV (or audio) path")
    parser.add_argument("--report", default="", help="Optional JSON report path")
    parser.add_argument(
        "--preset",
        default="podcast",
        choices=sorted(PRESETS),
        help="Voice enhance preset",
    )
    parser.add_argument(
        "--strength",
        type=float,
        default=1.0,
        help="Processing strength in [0, 1] (scales denoise mix and tone)",
    )
    parser.add_argument("--model-dir", default=DEFAULT_MODEL_DIR)
    parser.add_argument(
        "--model",
        default=DEFAULT_MODEL_ID,
        choices=sorted(MODELS),
        help="RNNoise weight id (std = official Xiph model packaged for arnndn)",
    )
    parser.add_argument(
        "--download-model",
        action="store_true",
        help="Fetch the official .rnnn weight into --model-dir if missing",
    )
    parser.add_argument(
        "--allow-dsp-fallback",
        action="store_true",
        help="If the RNNoise model cannot be used, fall back to FFmpeg afftdn "
        "(classical DSP). performsModelInference stays false.",
    )
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument(
        "--json",
        action="store_true",
        help="Write only the JSON report to stdout (always the default behaviour)",
    )
    args = parser.parse_args(argv)

    if not math.isfinite(args.strength) or args.strength < 0 or args.strength > 1:
        return _err(
            "VOICE_ENHANCE_INVALID_STRENGTH",
            f"strength must be a finite value in [0, 1], got {args.strength}",
            preset=args.preset,
        )

    input_path = Path(args.input)
    output_path = Path(args.output)
    if not str(args.input).strip():
        return _err("VOICE_ENHANCE_INVALID_REQUEST", "input path is empty", preset=args.preset)
    if not str(args.output).strip():
        return _err("VOICE_ENHANCE_INVALID_REQUEST", "output path is empty", preset=args.preset)
    if not input_path.is_file():
        return _err(
            "VOICE_ENHANCE_INPUT_MISSING",
            f"audio not found: {input_path}",
            preset=args.preset,
        )

    if not _ffmpeg_available(args.ffmpeg):
        return _err(
            "VOICE_ENHANCE_RUNTIME_UNAVAILABLE",
            f"ffmpeg not runnable: {args.ffmpeg}",
            preset=args.preset,
        )

    try:
        import numpy  # noqa: F401
    except Exception as exc:  # noqa: BLE001
        return _err(
            "VOICE_ENHANCE_RUNTIME_UNAVAILABLE",
            f"numpy import failed: {exc}",
            preset=args.preset,
            hint="Install into /workspace/venv-audio (not inside the git repo)",
        )

    use_arnndn = _filter_available(args.ffmpeg, "arnndn")
    model_path: Path | None = None
    model_meta: dict[str, str] | None = None
    fallback_reason = ""

    if use_arnndn:
        try:
            model_path, model_meta = _resolve_model(
                Path(args.model_dir), args.model, args.download_model
            )
        except FileNotFoundError as exc:
            fallback_reason = f"RNNoise model missing: {exc}"
            use_arnndn = False
        except Exception as exc:  # noqa: BLE001
            return _err(
                "VOICE_ENHANCE_MODEL_MISSING",
                str(exc),
                preset=args.preset,
                modelDir=args.model_dir,
                model=args.model,
            )
    else:
        fallback_reason = "ffmpeg arnndn filter is not available"

    if not use_arnndn:
        if not args.allow_dsp_fallback:
            return _err(
                "VOICE_ENHANCE_MODEL_MISSING" if "model" in fallback_reason.lower() else "VOICE_ENHANCE_RUNTIME_UNAVAILABLE",
                fallback_reason
                + ". Pass --allow-dsp-fallback to use classical FFmpeg afftdn; "
                "performsModelInference would be false.",
                preset=args.preset,
                modelDir=args.model_dir,
                model=args.model,
            )
        if not _filter_available(args.ffmpeg, "afftdn"):
            return _err(
                "VOICE_ENHANCE_RUNTIME_UNAVAILABLE",
                "Neither ffmpeg arnndn (RNNoise) nor afftdn is available",
                preset=args.preset,
            )

    scaled = _scaled_preset(args.preset, args.strength)
    filt = _voice_chain(scaled, model_path=model_path, use_arnndn=use_arnndn)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    proc = _run(
        [
            args.ffmpeg,
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(input_path),
            "-af",
            filt,
            "-c:a",
            "pcm_s16le",
            str(output_path),
        ]
    )
    if proc.returncode != 0 or not output_path.is_file() or output_path.stat().st_size == 0:
        return _err(
            "VOICE_ENHANCE_PROCESS_FAILED",
            proc.stderr[-2000:] if proc.stderr else "ffmpeg enhance produced no output",
            preset=args.preset,
            engineId=(model_meta or {}).get("engineId", "ffmpeg-afftdn") if use_arnndn else "ffmpeg-afftdn",
        )

    try:
        info = _probe(args.ffmpeg, output_path)
        with tempfile.TemporaryDirectory(prefix="studio-voice-enhance-") as tmp:
            in_wav = Path(tmp) / "input.wav"
            out_wav = Path(tmp) / "output.wav"
            _decode_pcm16_wav(args.ffmpeg, input_path, in_wav)
            _decode_pcm16_wav(args.ffmpeg, output_path, out_wav)
            input_floor = _noise_floor_dbfs(in_wav)
            output_floor = _noise_floor_dbfs(out_wav)
    except Exception as exc:  # noqa: BLE001
        return _err(
            "VOICE_ENHANCE_PROCESS_FAILED",
            f"failed to measure output: {exc}",
            preset=args.preset,
            outputPath=str(output_path),
        )

    reduction = input_floor - output_floor
    performs = bool(use_arnndn and model_path is not None)
    engine_id = (
        (model_meta or {}).get("engineId", "ffmpeg-arnndn-xiph-rnnoise-std")
        if performs
        else "ffmpeg-afftdn"
    )
    report: dict[str, Any] = {
        "ok": True,
        "engineId": engine_id,
        "performsModelInference": performs,
        "noiseFloorReductionDb": round(reduction, 4),
        "sampleRate": int(info["sampleRate"]),
        "durationSec": round(float(info["durationSec"]), 6),
        "channels": int(info["channels"]),
        "preset": args.preset,
        "outputPath": str(output_path),
        "errorCode": "",
        "message": (
            "Local RNNoise inference via FFmpeg arnndn"
            if performs
            else "Classical FFmpeg afftdn fallback; no neural model was run"
        ),
        "strength": args.strength,
        "inputNoiseFloorDbFs": round(input_floor, 4),
        "outputNoiseFloorDbFs": round(output_floor, 4),
        "modelId": args.model if performs else "",
        "modelPath": str(model_path) if performs and model_path is not None else "",
        "modelSource": (model_meta or {}).get("source", "") if performs else "",
        "filterGraph": filt if performs else filt,  # honest either way
        "schemaVersion": "studio.localVoiceEnhance.v1",
    }
    if not performs and fallback_reason:
        report["fallbackReason"] = fallback_reason

    text = json.dumps(report, ensure_ascii=False, separators=(",", ":"))
    print(text)
    if args.report:
        report_path = Path(args.report)
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(text + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
