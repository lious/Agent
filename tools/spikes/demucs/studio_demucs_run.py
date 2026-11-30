#!/usr/bin/env python3
"""Official Linux htdemucs run path (Increment 4.49 / ADR 0332).

Loads the already-installed official demucs-htdemucs@1.0.0 checkpoint
through facebookresearch/demucs v4.0.1 (source revision
ef66d254cd6d558e207eeff2c4b8d053db2e77dd). Decode is FFmpeg → f32
stereo 44.1 kHz → model domain [1, 2, T]. Inference uses official
demucs.apply.apply_model with shifts=0, product policy 6 s / 25%
overlap, and the official Transformer segment cap of 7.8 s (the
checkpoint's own model.segment). This is a single htdemucs model, not
the htdemucs_ft four-model bag. Cross-backend bit-exact is not claimed.
The original file is never overwritten.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np
import torch

OFFICIAL_DEMUCS_VERSION = "4.0.1"
OFFICIAL_DEMUCS_SOURCE_REVISION = "ef66d254cd6d558e207eeff2c4b8d053db2e77dd"
OFFICIAL_SOURCES = ["drums", "bass", "other", "vocals"]
OFFICIAL_SAMPLE_RATE = 44100
OFFICIAL_CHANNELS = 2
OFFICIAL_SEGMENT_CAP_S = 7.8
PRODUCT_SEGMENT_S = 6.0
PRODUCT_OVERLAP = 0.25
PRODUCT_SHIFTS = 0
PIN_SHA256 = "8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4"
PIN_SIZE = 84141911
CLIP_ABS_LIMIT = 1.0 + 1e-6


class RunnerError(Exception):
    def __init__(self, code: str, detail: str):
        super().__init__(f"{code}: {detail}")
        self.code = code
        self.detail = detail


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_f32_wav(path: Path, pcm: np.ndarray, samplerate: int) -> None:
    """Write IEEE-float stereo or mono WAV. pcm is [C, T] f32."""
    if pcm.ndim != 2:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "stem pcm must be [C, T]")
    channels, _count = pcm.shape
    frames = np.ascontiguousarray(pcm.T, dtype="<f4").tobytes()
    header = struct.pack(
        "<4sI4s4sIHHIIHH4sI",
        b"RIFF",
        36 + len(frames),
        b"WAVE",
        b"fmt ",
        16,
        3,
        channels,
        samplerate,
        samplerate * channels * 4,
        channels * 4,
        32,
        b"data",
        len(frames),
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(header + frames)


def ffmpeg_decode_f32_stereo_44100(path: Path) -> np.ndarray:
    """FFmpeg decode to f32 stereo 44.1 kHz, layout [2, T]."""
    command = [
        "ffmpeg",
        "-hide_banner",
        "-loglevel",
        "error",
        "-i",
        str(path),
        "-ac",
        "2",
        "-ar",
        str(OFFICIAL_SAMPLE_RATE),
        "-f",
        "f32le",
        "-acodec",
        "pcm_f32le",
        "pipe:1",
    ]
    proc = subprocess.run(command, check=False, capture_output=True)
    if proc.returncode != 0:
        err = proc.stderr.decode("utf-8", errors="replace")[:400]
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"ffmpeg decode failed: {err}")
    data = np.frombuffer(proc.stdout, dtype="<f4")
    if data.size == 0 or data.size % OFFICIAL_CHANNELS != 0:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            "ffmpeg produced an empty or truncated stereo stream",
        )
    return np.ascontiguousarray(data.reshape(-1, OFFICIAL_CHANNELS).T)


def load_official_htdemucs(checkpoint: Path, expect_sha256: str):
    """Load the pinned official single htdemucs checkpoint.

    demucs 4.0.1 `states.load_model(path)` calls `torch.load(path, 'cpu')`.
    Current torch defaults `weights_only=True`, which cannot reconstruct
    the official package dict (it contains klass/args/kwargs). The
    checkpoint is the already-pinned official artifact, so this runner
    loads that dict with `weights_only=False` and reconstructs the
    module through official `demucs.states.load_model`.
    """
    from demucs.apply import BagOfModels
    from demucs.htdemucs import HTDemucs
    from demucs.states import load_model

    if not checkpoint.is_file():
        raise RunnerError("MODEL_NOT_INSTALLED", str(checkpoint))
    size = checkpoint.stat().st_size
    digest = sha256_file(checkpoint)
    if size != PIN_SIZE or (expect_sha256 and digest != expect_sha256):
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", "digest")
    try:
        package = torch.load(str(checkpoint), map_location="cpu", weights_only=False)
        model = load_model(package)
    except Exception as exc:  # noqa: BLE001 — map official load failures
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"official load_model failed: {exc}") from exc
    if isinstance(model, BagOfModels) or type(model).__name__ != "HTDemucs":
        raise RunnerError("MODEL_ABI_UNVERIFIED", "checkpoint is not a single HTDemucs model")
    if not isinstance(model, HTDemucs):
        raise RunnerError("MODEL_ABI_UNVERIFIED", "checkpoint is not HTDemucs")
    if list(model.sources) != OFFICIAL_SOURCES:
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"unexpected sources {list(model.sources)}")
    if int(model.samplerate) != OFFICIAL_SAMPLE_RATE or int(model.audio_channels) != OFFICIAL_CHANNELS:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "unexpected samplerate or channel count")
    cap = float(model.segment)
    if abs(cap - OFFICIAL_SEGMENT_CAP_S) > 1e-9:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"checkpoint segment cap {cap} != official 7.8 s",
        )
    model.cpu()
    model.eval()
    return model, digest


def _map_apply_error(exc: BaseException) -> RunnerError:
    message = str(exc)
    lowered = message.lower()
    if "sum_weight" in lowered or "min() > 0" in message:
        return RunnerError("OLA_ZERO_BOUNDARY_WEIGHT", message)
    if "nan" in lowered:
        return RunnerError("OLA_NAN_OUTPUT", message)
    if "chunk" in lowered and "missing" in lowered:
        return RunnerError("OLA_CHUNK_MISSING", message)
    return RunnerError("MODEL_ABI_UNVERIFIED", f"apply_model failed: {message}")


def separate(
    model,
    mix: np.ndarray,
    *,
    segment: float,
    overlap: float,
    shifts: int,
    device: str,
    double_compensate_latency: bool,
) -> tuple[np.ndarray, dict[str, Any]]:
    """Official separate.py global-gain path + official apply_model OLA."""
    from demucs.apply import apply_model

    if double_compensate_latency:
        raise RunnerError("DOUBLE_LATENCY_COMPENSATION", "latency")
    if shifts != 0:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "product policy requires shifts=0")
    if segment <= 0 or segment - OFFICIAL_SEGMENT_CAP_S > 1e-9:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"segment {segment} exceeds official cap {OFFICIAL_SEGMENT_CAP_S}",
        )
    if overlap <= 0 or overlap >= 1:
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"invalid overlap {overlap}")

    wav = torch.from_numpy(np.ascontiguousarray(mix, dtype=np.float32))
    if wav.ndim != 2 or wav.shape[0] != OFFICIAL_CHANNELS:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "mix must be [2, T]")
    source_count = int(wav.shape[-1])
    if source_count <= 0:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "empty mix")

    ref = wav.mean(0)
    gain_mean = float(ref.mean())
    gain_std = float(ref.std())
    if gain_std == 0.0:
        gain_std = 1.0
    normalized = (wav - gain_mean) / gain_std
    try:
        with torch.no_grad():
            sources = apply_model(
                model,
                normalized[None],
                device=device,
                shifts=0,
                split=True,
                overlap=overlap,
                progress=False,
                num_workers=0,
                segment=segment,
            )[0]
    except RunnerError:
        raise
    except Exception as exc:  # noqa: BLE001
        raise _map_apply_error(exc) from exc

    sources = sources * gain_std + gain_mean
    if sources.ndim != 3:
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"unexpected sources rank {tuple(sources.shape)}")
    if sources.shape[0] != 4 or sources.shape[1] != OFFICIAL_CHANNELS:
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"expected [4, 2, T], got {tuple(sources.shape)}")
    if int(sources.shape[-1]) < source_count:
        raise RunnerError("CROSSFADE_SHORTENS", "ola")
    if int(sources.shape[-1]) > source_count:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "apply_model returned a longer file than the source")
    if not torch.isfinite(sources).all():
        raise RunnerError("OLA_NAN_OUTPUT", "ola")
    has_clip = bool((sources.abs() > CLIP_ABS_LIMIT).any().item())
    if has_clip:
        raise RunnerError("OLA_CLIP", "ola")

    stems = sources.cpu().numpy().astype(np.float32, copy=True)
    residual = mix.astype(np.float64) - stems.sum(axis=0, dtype=np.float64)
    mix_ms = float(np.mean(mix.astype(np.float64) ** 2))
    residual_ms = float(np.mean(residual ** 2))
    residual_relative_rms = float(np.sqrt(residual_ms) / (np.sqrt(mix_ms) + 1e-12))
    reconstructed = stems.sum(axis=0, dtype=np.float64) + residual
    recon_err = reconstructed - mix.astype(np.float64)
    recon_relative_rms = float(
        np.sqrt(np.mean(recon_err ** 2)) / (np.sqrt(mix_ms) + 1e-12)
    )
    meta = {
        "normalization": {
            "kind": "official-separate-global-mean-std",
            "mean": gain_mean,
            "std": gain_std,
            "perStemPeakNormalize": False,
        },
        "residualEnergy": residual_ms * source_count * OFFICIAL_CHANNELS,
        "residualMeanSquare": residual_ms,
        "residualRelativeRms": residual_relative_rms,
        "residualIsZeroClaimed": False,
        "reconstructionWithResidualRelativeRms": recon_relative_rms,
        "hasNan": False,
        "hasClip": False,
        "latencySamples": 0,
        "segmentSeconds": segment,
        "overlap": overlap,
        "shifts": 0,
        "inputSampleCount": source_count,
        "outputSampleCount": int(stems.shape[-1]),
    }
    return stems, meta


def run(args: argparse.Namespace) -> dict[str, Any]:
    if args.double_compensate_latency:
        raise RunnerError("DOUBLE_LATENCY_COMPENSATION", "latency")
    checkpoint = Path(args.checkpoint)
    model, digest = load_official_htdemucs(checkpoint, args.expect_sha256)
    report: dict[str, Any] = {
        "version": OFFICIAL_DEMUCS_VERSION,
        "sourceRevision": OFFICIAL_DEMUCS_SOURCE_REVISION,
        "modelName": "htdemucs",
        "bagOfModels": False,
        "htdemucsFt": False,
        "sources": list(OFFICIAL_SOURCES),
        "sampleRate": OFFICIAL_SAMPLE_RATE,
        "channels": OFFICIAL_CHANNELS,
        "checkpointPath": str(checkpoint),
        "checkpointSha256": digest,
        "segmentCapSeconds": OFFICIAL_SEGMENT_CAP_S,
        "segmentSeconds": args.segment,
        "overlap": args.overlap,
        "shifts": 0,
        "device": args.device,
        "crossBackendBitExactClaimed": False,
        "originalOverwritten": False,
        "cloudJobStarted": False,
        "unofficialQuantizationUsed": False,
        "loadOnly": bool(args.load_only),
    }
    if args.load_only:
        return report

    wav_path = Path(args.wav)
    if not wav_path.is_file():
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"missing input {wav_path}")
    if args.output_dir is not None:
        out_dir = Path(args.output_dir)
        # Never write over the original audio file.
        if any((out_dir / name).resolve() == wav_path.resolve() for name in (*OFFICIAL_SOURCES, wav_path.name)):
            raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")

    mix = ffmpeg_decode_f32_stereo_44100(wav_path)
    stems, meta = separate(
        model,
        mix,
        segment=args.segment,
        overlap=args.overlap,
        shifts=0,
        device=args.device,
        double_compensate_latency=False,
    )
    report.update(meta)
    report["stemLayout"] = "[1,4,2,T] squeezed to [4,2,T]"
    report["stemsMode"] = args.stems
    report["stemPaths"] = {}
    if args.output_dir is not None:
        out_dir = Path(args.output_dir)
        out_dir.mkdir(parents=True, exist_ok=True)
        for index, name in enumerate(OFFICIAL_SOURCES):
            dest = out_dir / f"{name}.wav"
            if dest.resolve() == wav_path.resolve():
                raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
            write_f32_wav(dest, stems[index], OFFICIAL_SAMPLE_RATE)
            report["stemPaths"][name] = str(dest)
    if args.stems == "two":
        vocals = stems[OFFICIAL_SOURCES.index("vocals")]
        accompaniment = mix - vocals
        report["twoStem"] = {
            "enabled": True,
            "vocals": "vocals",
            "accompanimentDefinition": "original-minus-vocals",
            "containsResidual": True,
            "pureModelAccompanimentClaimed": False,
        }
        if args.output_dir is not None:
            dest = Path(args.output_dir) / "accompaniment.wav"
            if dest.resolve() == wav_path.resolve():
                raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
            write_f32_wav(dest, accompaniment.astype(np.float32, copy=False), OFFICIAL_SAMPLE_RATE)
            report["stemPaths"]["accompaniment"] = str(dest)
            report["stemPaths"]["vocalsTwoStem"] = report["stemPaths"]["vocals"]
    else:
        report["twoStem"] = {
            "enabled": False,
            "accompanimentDefinition": "original-minus-vocals",
            "containsResidual": True,
            "pureModelAccompanimentClaimed": False,
        }
    report["originalPath"] = str(wav_path)
    report["originalStillPresent"] = wav_path.is_file()
    return report


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Official Linux htdemucs run path")
    parser.add_argument("--checkpoint", required=True)
    parser.add_argument("--expect-sha256", default=PIN_SHA256)
    parser.add_argument("--wav", default=None)
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--output-dir", default=None)
    parser.add_argument("--segment", type=float, default=PRODUCT_SEGMENT_S)
    parser.add_argument("--overlap", type=float, default=PRODUCT_OVERLAP)
    parser.add_argument("--shifts", type=int, default=PRODUCT_SHIFTS)
    parser.add_argument("--stems", choices=("four", "two"), default="four")
    parser.add_argument("--device", default="cpu")
    parser.add_argument("--load-only", action="store_true")
    parser.add_argument("--double-compensate-latency", action="store_true")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    out_json = Path(args.output_json)
    if args.shifts != 0:
        err = {"code": "MODEL_ABI_UNVERIFIED", "detail": "product policy requires shifts=0"}
        out_json.write_text(json.dumps(err, indent=2) + "\n")
        print(json.dumps(err), file=sys.stderr)
        return 2
    if not args.load_only and not args.wav:
        err = {"code": "MODEL_ABI_UNVERIFIED", "detail": "--wav is required unless --load-only"}
        out_json.write_text(json.dumps(err, indent=2) + "\n")
        print(json.dumps(err), file=sys.stderr)
        return 2
    try:
        report = run(args)
        report["code"] = "OK"
        out_json.parent.mkdir(parents=True, exist_ok=True)
        out_json.write_text(json.dumps(report, indent=2) + "\n")
        return 0
    except RunnerError as exc:
        payload = {"code": exc.code, "detail": exc.detail, "cloudJobStarted": False}
        out_json.parent.mkdir(parents=True, exist_ok=True)
        out_json.write_text(json.dumps(payload, indent=2) + "\n")
        print(json.dumps(payload), file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
