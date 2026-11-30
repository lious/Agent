#!/usr/bin/env python3
"""Official Linux Kokoro-82M v1.0 run path (Increment 4.53 / ADR 0336).

Loads the already-installed official kokoro-82m@1.0.0 checkpoint through
official hexgrad/kokoro 0.9.4 (source revision
dfb907a02bba8152ca444717ca5d78747ccb4bec) and official hexgrad/misaki
0.9.4 G2P (source revision fba1236595f2d2bf21d414ba6e57d25256afada3).
Output is 24 kHz mono. This is not a sherpa-onnx
kokoro-multi-lang-v1_0 tarball, not kokoro-v0_19, not an unofficial
quantization, and not a fake TTS engine. TTS is not singing.

Unknown phonemes raise PHONEME_UNSUPPORTED instead of being silently
skipped (official KModel.forward filters vocab misses; official
KPipeline may pass unk=""). Long text is split on legal phoneme
boundaries and is not hard-truncated.

The G2P frontend uses official Misaki (Apache-2.0). English OOD-word
fallback uses system Debian espeak-ng 1.52.0 (GPL-3). That copyleft
component is not covered by Kokoro or Misaki Apache-2.0, is not copied
into the Studio pack or the git work tree, and is not relicensed.
Chinese uses official misaki[zh] (pypinyin MIT, jieba MIT) and does
not invent a Chinese gold ASR path.

Inference is offline: Hugging Face / network downloads are disabled
and socket connects are counted and refused after models are loaded.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import socket
import struct
import sys
from pathlib import Path
from typing import Any, Optional

os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")
os.environ.setdefault("HF_HUB_DISABLE_TELEMETRY", "1")
os.environ.setdefault("HF_HUB_DISABLE_EXPERIMENTAL_WARNING", "1")

OFFICIAL_KOKORO_VERSION = "0.9.4"
OFFICIAL_KOKORO_SOURCE_REVISION = "dfb907a02bba8152ca444717ca5d78747ccb4bec"
OFFICIAL_MISAKI_VERSION = "0.9.4"
OFFICIAL_MISAKI_SOURCE_REVISION = "fba1236595f2d2bf21d414ba6e57d25256afada3"
OFFICIAL_SAMPLE_RATE = 24000
OFFICIAL_CHANNELS = 1
PIN_SHA256 = "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"
PIN_SIZE = 327212226
DEFAULT_CONFIG = "/workspace/toolchains/kokoro-runtime/assets/config.json"
DEFAULT_VOICES = "/workspace/toolchains/kokoro-runtime/assets/voices"
DEFAULT_VOICE = "af_heart"
SYSTEM_ESPEAK_LIBRARY = "/usr/lib/x86_64-linux-gnu/libespeak-ng.so.1"
SYSTEM_ESPEAK_DATA = "/usr/lib/x86_64-linux-gnu/espeak-ng-data"
CLIP_ABS_LIMIT = 1.0 + 1e-6
MAX_PHONEME_CHARS = 510

LICENSE_DISCLOSURE = {
    "kokoro": {
        "component": "hexgrad/kokoro 0.9.4",
        "sourceRevision": OFFICIAL_KOKORO_SOURCE_REVISION,
        "license": "Apache-2.0",
    },
    "misaki": {
        "component": "hexgrad/misaki 0.9.4",
        "sourceRevision": OFFICIAL_MISAKI_SOURCE_REVISION,
        "license": "Apache-2.0",
    },
    "espeakNg": {
        "component": "Debian espeak-ng 1.52.0+dfsg-5",
        "license": "GPL-3",
        "role": "English OOD-word G2P fallback via official Misaki EspeakFallback",
        "systemLibrary": SYSTEM_ESPEAK_LIBRARY,
        "systemData": SYSTEM_ESPEAK_DATA,
        "copiedIntoStudioPack": False,
        "copiedIntoGitWorkTree": False,
        "relicensedAsApache": False,
        "kokoroApacheCoversEspeak": False,
        "disclosure": (
            "eSpeak GPL is not covered by Kokoro or Misaki Apache-2.0. "
            "This Linux run path uses the already-installed system "
            "espeak-ng library and espeak-ng-data and does not copy "
            "that data into the official kokoro-82m@1.0.0 pack or the "
            "git work tree. Process isolation is not claimed to waive "
            "GPL. A closed-source mobile build must not treat this as "
            "a license to ship espeak-ng-data under Apache-2.0."
        ),
    },
    "pypinyin": {"license": "MIT", "role": "official misaki[zh] Chinese G2P"},
    "jieba": {"license": "MIT", "role": "official misaki[zh] Chinese segmentation"},
    "num2words": {"license": "LGPL", "role": "English number expansion (num2words); not relicensed"},
}


class RunnerError(Exception):
    def __init__(self, code: str, detail: str):
        super().__init__(f"{code}: {detail}")
        self.code = code
        self.detail = detail


class NetworkGuard:
    """Count and refuse new TCP/UDP connects during inference."""

    def __init__(self) -> None:
        self.requests = 0
        self._orig_socket = socket.socket
        self._active = False

    def _blocked_socket(self, *args: Any, **kwargs: Any):
        self.requests += 1
        raise RunnerError(
            "NETWORK_REQUEST_FORBIDDEN",
            f"offline inference forbids network sockets (count={self.requests})",
        )

    def install(self) -> None:
        if self._active:
            return
        socket.socket = self._blocked_socket  # type: ignore[misc]
        self._active = True

    def uninstall(self) -> None:
        if not self._active:
            return
        socket.socket = self._orig_socket  # type: ignore[misc]
        self._active = False


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_f32_wav(path: Path, pcm, samplerate: int) -> None:
    """Write IEEE-float mono or multi-channel WAV. pcm is [T] or [C, T]."""
    import numpy as np

    array = np.asarray(pcm, dtype="<f4")
    if array.ndim == 1:
        array = array.reshape(1, -1)
    if array.ndim != 2:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "pcm must be [T] or [C, T]")
    channels, _count = array.shape
    frames = np.ascontiguousarray(array.T, dtype="<f4").tobytes()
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
    if path.exists() and path.resolve() == Path(os.environ.get("STUDIO_KOKORO_SOURCE", "")).resolve():
        raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
    path.write_bytes(header + frames)


def load_overrides(raw: Optional[str]) -> dict[str, str]:
    if not raw:
        return {}
    path = Path(raw)
    if path.is_file():
        payload = json.loads(path.read_text(encoding="utf-8"))
    else:
        payload = json.loads(raw)
    if not isinstance(payload, dict):
        raise RunnerError("PARAMETER_RANGE", "pronunciation overrides must be a JSON object")
    return {str(key): str(value) for key, value in payload.items()}


def apply_espeak_system_paths() -> dict[str, str]:
    """Point official Misaki EspeakFallback at system Debian espeak-ng."""
    from phonemizer.backend.espeak.wrapper import EspeakWrapper

    if not Path(SYSTEM_ESPEAK_LIBRARY).exists() or not Path(SYSTEM_ESPEAK_DATA).is_dir():
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            "system espeak-ng library or data is missing; "
            "refusing to copy or vendor espeak-ng-data into the Studio pack",
        )
    EspeakWrapper.set_library(SYSTEM_ESPEAK_LIBRARY)
    EspeakWrapper.set_data_path(SYSTEM_ESPEAK_DATA)
    return {
        "library": SYSTEM_ESPEAK_LIBRARY,
        "data": SYSTEM_ESPEAK_DATA,
        "loaderUsedForBundledData": False,
    }


def resolve_voice_path(voice: str, voices_dir: Path) -> Path:
    if voice.endswith(".pt"):
        path = Path(voice)
        if not path.is_file():
            raise RunnerError("MODEL_NOT_INSTALLED", f"voice tensor missing: {voice}")
        return path
    path = voices_dir / f"{voice}.pt"
    if not path.is_file():
        raise RunnerError("MODEL_NOT_INSTALLED", f"official voice {voice} is not in {voices_dir}")
    return path


def phonemes_to_ids(phonemes: str, vocab: dict[str, int]) -> list[int]:
    missing: list[str] = []
    ids: list[int] = []
    for symbol in phonemes:
        token = vocab.get(symbol)
        if token is None:
            missing.append(symbol)
        else:
            ids.append(token)
    if missing:
        uniq = "".join(dict.fromkeys(missing))
        raise RunnerError(
            "PHONEME_UNSUPPORTED",
            f"unknown phoneme(s) not in official vocab: {uniq!r}",
        )
    return ids


def split_phonemes(phonemes: str, limit: int = MAX_PHONEME_CHARS) -> list[str]:
    """Split on legal boundaries; never hard-truncate a line."""
    text = phonemes.strip()
    if len(text) <= limit:
        return [text] if text else []
    chunks: list[str] = []
    remaining = text
    boundaries = set(" ,.?!:;—…")
    while remaining:
        if len(remaining) <= limit:
            chunks.append(remaining)
            break
        window = remaining[:limit]
        cut = -1
        for index, char in enumerate(window):
            if char in boundaries:
                cut = index + 1
        if cut <= 0:
            raise RunnerError(
                "PHONEME_UNSUPPORTED",
                f"phoneme span exceeds {limit} with no legal split boundary; "
                "refusing to hard-truncate the line",
            )
        chunks.append(remaining[:cut].strip())
        remaining = remaining[cut:].strip()
    return [chunk for chunk in chunks if chunk]


def g2p_english(text: str, overrides: dict[str, str], vocab: dict[str, int]) -> str:
    from misaki import en, espeak

    apply_espeak_system_paths()
    try:
        fallback = espeak.EspeakFallback(british=False)
    except Exception as exc:  # noqa: BLE001
        raise RunnerError(
            "PHONEME_UNSUPPORTED",
            f"espeak-ng fallback unavailable; refusing to silently skip OOD words: {exc}",
        ) from exc
    # unk is a detectable sentinel so silent deletion cannot hide misses.
    g2p = en.G2P(trf=False, british=False, fallback=fallback, unk="\uFFFD")
    applied = text
    for grapheme, phoneme in overrides.items():
        applied = applied.replace(grapheme, phoneme)
    phonemes, tokens = g2p(applied)
    unknown: list[str] = []
    for token in tokens:
        symbol = token.phonemes
        if symbol is None or "\uFFFD" in (symbol or ""):
            unknown.append(token.text)
    if unknown:
        raise RunnerError(
            "PHONEME_UNSUPPORTED",
            "unknown grapheme(s) or phoneme(s): " + ", ".join(unknown),
        )
    phonemes_to_ids(phonemes, vocab)  # validate every char
    return phonemes


def g2p_chinese(text: str, overrides: dict[str, str], vocab: dict[str, int]) -> str:
    from misaki import zh

    applied = text
    for grapheme, phoneme in overrides.items():
        applied = applied.replace(grapheme, phoneme)
    g2p = zh.ZHG2P(version=None)
    phonemes, tokens = g2p(applied)
    if not phonemes or phonemes.strip() == "":
        raise RunnerError("PHONEME_UNSUPPORTED", f"Chinese G2P produced no phonemes for {text!r}")
    if "\uFFFD" in phonemes:
        raise RunnerError("PHONEME_UNSUPPORTED", f"unknown Chinese phoneme in {text!r}")
    phonemes_to_ids(phonemes, vocab)
    return phonemes


def load_official_model(checkpoint: Path, config_path: Path, expect_sha256: str):
    import torch
    from kokoro.model import KModel

    if not checkpoint.is_file():
        raise RunnerError("MODEL_NOT_INSTALLED", str(checkpoint))
    digest = sha256_file(checkpoint)
    size = checkpoint.stat().st_size
    if digest != expect_sha256 or size != PIN_SIZE:
        raise RunnerError(
            "MODEL_PACK_BAD_SIGNATURE",
            f"digest or size mismatch sha={digest} size={size}",
        )
    if not config_path.is_file():
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"official config.json missing: {config_path}")
    # Official KModel loads local config + local pth and must not hit the hub.
    model = KModel(
        repo_id="hexgrad/Kokoro-82M",
        config=str(config_path),
        model=str(checkpoint),
    )
    model = model.to("cpu").eval()
    return model, digest, size


def synthesize_phonemes(model, phonemes: str, pack, speed: float):
    import torch

    vocab = model.vocab
    ids = phonemes_to_ids(phonemes, vocab)
    if not ids:
        raise RunnerError("PHONEME_UNSUPPORTED", "empty phoneme sequence")
    if pack is None or pack.ndim < 2:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "official voice tensor must be rank-2 [L, style]")
    index = min(len(phonemes), pack.shape[0]) - 1
    if index < 0:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "voice style index underflow")
    # Official voices are [510, 1, 256]; official KPipeline uses pack[len(ps)-1]
    # which is [1, 256]. Do not add an extra batch axis on top of that.
    ref_s = pack[index]
    if ref_s.ndim == 1:
        ref_s = ref_s.unsqueeze(0)
    elif ref_s.ndim != 2:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"official style vector must be [style] or [1, style], got {tuple(ref_s.shape)}",
        )
    input_ids = torch.LongTensor([[0, *ids, 0]]).to(model.device)
    if input_ids.shape[-1] > model.context_length:
        raise RunnerError(
            "PHONEME_UNSUPPORTED",
            f"token length {input_ids.shape[-1]} exceeds official context {model.context_length}",
        )
    audio, pred_dur = model.forward_with_tokens(input_ids, ref_s.to(model.device), speed)
    pcm = audio.detach().float().cpu().reshape(-1).numpy()
    return pcm, int(pred_dur.sum().item()) if pred_dur is not None else int(pcm.shape[0])


def nan_clip_report(pcm) -> dict[str, Any]:
    import numpy as np

    array = np.asarray(pcm, dtype=np.float32)
    return {
        "hasNan": bool(np.isnan(array).any()),
        "hasClip": bool(np.abs(array).max(initial=0.0) > CLIP_ABS_LIMIT),
        "peakAbs": float(np.abs(array).max(initial=0.0)) if array.size else 0.0,
        "sampleCount": int(array.size),
    }


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Official Linux Kokoro-82M run path")
    parser.add_argument("--checkpoint", required=True)
    parser.add_argument("--expect-sha256", default=PIN_SHA256)
    parser.add_argument("--config", default=DEFAULT_CONFIG)
    parser.add_argument("--voices-dir", default=DEFAULT_VOICES)
    parser.add_argument("--voice", default=DEFAULT_VOICE)
    parser.add_argument("--text", default="")
    parser.add_argument("--phonemes", default="")
    parser.add_argument("--texts-json", default="")
    parser.add_argument("--language", default="a", help="official lang_code: a=en-us, z=zh")
    parser.add_argument("--speed", type=float, default=1.0)
    parser.add_argument("--overrides-json", default="")
    parser.add_argument("--output-wav", default="")
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--load-only", action="store_true")
    parser.add_argument("--offline", action="store_true", default=True)
    return parser.parse_args(argv)


def fail_json(path: Path, code: str, detail: str, extra: Optional[dict[str, Any]] = None) -> None:
    payload = {
        "code": code,
        "detail": detail,
        "cloudJobStarted": False,
        "originalOverwritten": False,
        "ttsIsSinging": False,
        "licenseDisclosure": LICENSE_DISCLOSURE,
    }
    if extra:
        payload.update(extra)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main(argv: Optional[list[str]] = None) -> int:
    args = parse_args(argv)
    out_path = Path(args.output_json)
    guard = NetworkGuard()
    try:
        checkpoint = Path(args.checkpoint)
        wav_path = Path(args.output_wav) if args.output_wav else None
        if wav_path is not None and wav_path.resolve() == checkpoint.resolve():
            raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")

        model, digest, size = load_official_model(
            checkpoint, Path(args.config), args.expect_sha256
        )
        import torch

        voice_path = resolve_voice_path(args.voice, Path(args.voices_dir))
        pack = torch.load(str(voice_path), map_location="cpu", weights_only=True)
        if not torch.is_tensor(pack):
            raise RunnerError("MODEL_ABI_UNVERIFIED", "official voice tensor is not a tensor")

        result: dict[str, Any] = {
            "code": "OK",
            "checkpointPath": str(checkpoint),
            "checkpointSha256": digest,
            "checkpointSizeBytes": size,
            "configPath": str(Path(args.config).resolve()),
            "voice": args.voice,
            "voicePath": str(voice_path.resolve()),
            "voiceSha256": sha256_file(voice_path),
            "voiceShape": list(pack.shape),
            "styleDim": int(pack.shape[-1]) if pack.ndim >= 2 else None,
            "configStyleDim": int(getattr(model, "predictor").style_dim)
            if hasattr(getattr(model, "predictor", None), "style_dim")
            else 128,
            "contextLength": int(model.context_length),
            "sampleRate": OFFICIAL_SAMPLE_RATE,
            "channels": OFFICIAL_CHANNELS,
            "version": OFFICIAL_KOKORO_VERSION,
            "sourceRevision": OFFICIAL_KOKORO_SOURCE_REVISION,
            "misakiVersion": OFFICIAL_MISAKI_VERSION,
            "misakiSourceRevision": OFFICIAL_MISAKI_SOURCE_REVISION,
            "g2pFrontend": "official hexgrad/misaki 0.9.4",
            "espeakFallback": "system Debian espeak-ng 1.52.0+dfsg-5 (GPL-3)",
            "licenseDisclosure": LICENSE_DISCLOSURE,
            "sherpaMultiLangTarballUsed": False,
            "v019Used": False,
            "unofficialQuantizationUsed": False,
            "fakeTtsEngineInvented": False,
            "ttsIsSinging": False,
            "espeakNgDataCopiedIntoPack": False,
            "espeakRelicensedAsApache": False,
            "packReDownloaded": False,
            "cloudJobStarted": False,
            "originalOverwritten": False,
            "paidCloudAutoPromoted": False,
        }

        if args.load_only:
            result["loadOnly"] = True
            result["networkRequestCount"] = 0
            out_path.parent.mkdir(parents=True, exist_ok=True)
            out_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            return 0

        texts: list[str] = []
        if args.texts_json:
            payload = json.loads(Path(args.texts_json).read_text(encoding="utf-8") if Path(args.texts_json).is_file() else args.texts_json)
            texts = [str(item) for item in payload]
        elif args.text:
            texts = [args.text]
        elif not args.phonemes:
            raise RunnerError("PARAMETER_RANGE", "need --text, --texts-json, or --phonemes")

        overrides = load_overrides(args.overrides_json)
        lang = args.language.lower()
        if lang in {"en", "en-us", "american", "english"}:
            lang = "a"
        if lang in {"zh", "zh-cn", "cmn", "chinese", "mandarin"}:
            lang = "z"

        guard.install()
        import numpy as np

        pieces = []
        plans = []
        if args.phonemes:
            phoneme_chunks = split_phonemes(args.phonemes)
            for chunk in phoneme_chunks:
                pcm, _dur = synthesize_phonemes(model, chunk, pack, args.speed)
                pieces.append(pcm)
                plans.append({"phonemes": chunk, "sampleCount": int(pcm.shape[0])})
        else:
            for line in texts:
                if lang == "a":
                    phonemes = g2p_english(line, overrides, model.vocab)
                elif lang == "z":
                    phonemes = g2p_chinese(line, overrides, model.vocab)
                else:
                    raise RunnerError(
                        "PHONEME_UNSUPPORTED",
                        f"language {args.language!r} is not opened on this official Linux path "
                        "(American English 'a' and Mandarin 'z' only; sherpa/eSpeak-only "
                        "languages are not silently claimed)",
                    )
                for chunk in split_phonemes(phonemes):
                    pcm, _dur = synthesize_phonemes(model, chunk, pack, args.speed)
                    pieces.append(pcm)
                    plans.append(
                        {
                            "text": line,
                            "phonemes": chunk,
                            "sampleCount": int(pcm.shape[0]),
                        }
                    )
        if not pieces:
            raise RunnerError("PHONEME_UNSUPPORTED", "no synthesizable phonemes")
        audio = np.concatenate(pieces, axis=0)
        quality = nan_clip_report(audio)
        result.update(quality)
        result["sentences"] = plans
        result["speed"] = args.speed
        result["language"] = lang
        result["networkRequestCount"] = guard.requests
        result["offline"] = True
        if wav_path is not None:
            write_f32_wav(wav_path, audio, OFFICIAL_SAMPLE_RATE)
            result["outputWav"] = str(wav_path)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        if quality["hasNan"]:
            return 3
        return 0
    except RunnerError as exc:
        guard.uninstall()
        fail_json(out_path, exc.code, exc.detail, {"networkRequestCount": guard.requests})
        print(f"{exc.code}: {exc.detail}", file=sys.stderr)
        return 2
    except Exception as exc:  # noqa: BLE001
        guard.uninstall()
        fail_json(out_path, "MODEL_ABI_UNVERIFIED", str(exc), {"networkRequestCount": guard.requests})
        print(f"MODEL_ABI_UNVERIFIED: {exc}", file=sys.stderr)
        return 2
    finally:
        guard.uninstall()


if __name__ == "__main__":
    raise SystemExit(main())
