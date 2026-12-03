#!/usr/bin/env python3
"""Local Whisper word-level ASR runner (faster-whisper).

Weights live outside the git repo (default: /workspace/models/whisper).
Never fabricates transcripts: structured JSON errors on missing runtime/model/audio.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
import wave
from pathlib import Path


DEFAULT_MODEL_DIR = "/workspace/models/whisper"
DEFAULT_MODEL_NAME = "tiny.en"
DEFAULT_VENV_PYTHON = "/workspace/venv-asr/bin/python"


def _err(code: str, message: str, **extra) -> int:
    payload = {"ok": False, "error": {"code": code, "message": message, **extra}}
    print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    return 1


def _ffmpeg_to_16k_mono(src: Path, dst: Path, ffmpeg: str) -> None:
    cmd = [
        ffmpeg,
        "-y",
        "-i",
        str(src),
        "-ac",
        "1",
        "-ar",
        "16000",
        "-c:a",
        "pcm_s16le",
        str(dst),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(proc.stderr[-2000:] if proc.stderr else "ffmpeg failed")


def _load_wav_f32(path: Path):
    import numpy as np

    with wave.open(str(path), "rb") as w:
        if w.getnchannels() != 1 or w.getframerate() != 16000 or w.getsampwidth() != 2:
            raise RuntimeError("expected 16kHz mono s16le wav")
        raw = w.readframes(w.getnframes())
        return np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="Local Whisper word-level transcription")
    p.add_argument("--audio", required=True, help="Input audio or video path")
    p.add_argument("--model-dir", default=DEFAULT_MODEL_DIR)
    p.add_argument("--model", default=DEFAULT_MODEL_NAME, help="Model name, e.g. tiny.en")
    p.add_argument("--language", default=None, help="Force language code (optional)")
    p.add_argument("--ffmpeg", default="ffmpeg")
    p.add_argument("--device", default="cpu")
    p.add_argument("--compute-type", default="int8")
    args = p.parse_args(argv)

    audio_path = Path(args.audio)
    if not audio_path.is_file():
        return _err("ASR_AUDIO_MISSING", f"audio not found: {audio_path}")

    model_dir = Path(args.model_dir)
    if not model_dir.is_dir():
        return _err(
            "ASR_MODEL_MISSING",
            f"model directory missing: {model_dir}",
            modelDir=str(model_dir),
            model=args.model,
        )

    try:
        from faster_whisper import WhisperModel
    except Exception as e:  # noqa: BLE001
        return _err(
            "ASR_RUNTIME_UNAVAILABLE",
            f"faster-whisper import failed: {e}",
            hint="Install into /workspace/venv-asr (not inside the git repo)",
        )

    try:
        import numpy as np  # noqa: F401
    except Exception as e:  # noqa: BLE001
        return _err("ASR_RUNTIME_UNAVAILABLE", f"numpy import failed: {e}")

    # Ensure ffmpeg exists
    try:
        subprocess.run([args.ffmpeg, "-version"], capture_output=True, check=True)
    except Exception:
        return _err("ASR_FFMPEG_UNAVAILABLE", f"ffmpeg not runnable: {args.ffmpeg}")

    with tempfile.TemporaryDirectory(prefix="studio-asr-") as tmp:
        wav16 = Path(tmp) / "audio16k.wav"
        try:
            _ffmpeg_to_16k_mono(audio_path, wav16, args.ffmpeg)
            audio = _load_wav_f32(wav16)
        except Exception as e:  # noqa: BLE001
            return _err("ASR_AUDIO_DECODE_FAILED", str(e))

        t0 = time.time()
        try:
            model = WhisperModel(
                args.model,
                device=args.device,
                compute_type=args.compute_type,
                download_root=str(model_dir),
            )
            segments, info = model.transcribe(
                audio,
                word_timestamps=True,
                language=args.language,
                vad_filter=False,
            )
            words = []
            for seg in segments:
                if not seg.words:
                    continue
                for w in seg.words:
                    text = (w.word or "").strip()
                    if not text:
                        continue
                    start_ms = int(round(float(w.start) * 1000))
                    end_ms = int(round(float(w.end) * 1000))
                    if end_ms < start_ms:
                        end_ms = start_ms
                    words.append(
                        {
                            "text": text,
                            "startMs": start_ms,
                            "endMs": end_ms,
                            "confidence": float(getattr(w, "probability", 0.0) or 0.0),
                        }
                    )
        except Exception as e:  # noqa: BLE001
            return _err("ASR_TRANSCRIBE_FAILED", str(e), model=args.model)

        elapsed_ms = int(round((time.time() - t0) * 1000))
        duration_ms = int(round(float(getattr(info, "duration", len(audio) / 16000.0)) * 1000))
        # Monotonic soft fix: never invent words; only clamp non-monotonic ends.
        prev_end = 0
        for w in words:
            if w["startMs"] < prev_end:
                w["startMs"] = prev_end
            if w["endMs"] < w["startMs"]:
                w["endMs"] = w["startMs"]
            prev_end = w["endMs"]

        payload = {
            "ok": True,
            "model": args.model,
            "modelDir": str(model_dir),
            "language": getattr(info, "language", args.language) or "und",
            "durationMs": duration_ms,
            "elapsedMs": elapsed_ms,
            "backend": "faster-whisper",
            "words": words,
        }
        print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
        return 0


if __name__ == "__main__":
    # Prefer being executed by /workspace/venv-asr/bin/python
    if not any(p in sys.executable for p in ("venv-asr", "faster")):
        # Still allow direct execution if deps are present.
        pass
    raise SystemExit(main())
